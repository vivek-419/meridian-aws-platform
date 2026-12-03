import json
import os

import boto3
import pytest
from moto import mock_aws

import handler
import worker


@pytest.fixture
def aws_env(monkeypatch):
    with mock_aws():
        ddb = boto3.resource("dynamodb", region_name="us-east-1")
        ddb.create_table(
            TableName="meridian-orders",
            KeySchema=[{"AttributeName": "order_id", "KeyType": "HASH"}],
            AttributeDefinitions=[
                {"AttributeName": "order_id", "AttributeType": "S"},
                {"AttributeName": "user_sub", "AttributeType": "S"},
            ],
            GlobalSecondaryIndexes=[
                {
                    "IndexName": "user_sub-index",
                    "KeySchema": [{"AttributeName": "user_sub", "KeyType": "HASH"}],
                    "Projection": {"ProjectionType": "ALL"},
                }
            ],
            BillingMode="PAY_PER_REQUEST",
        )
        sns = boto3.client("sns", region_name="us-east-1")
        topic_arn = sns.create_topic(Name="order-events")["TopicArn"]
        sqs = boto3.client("sqs", region_name="us-east-1")
        q_url = sqs.create_queue(QueueName="orders-worker")["QueueUrl"]
        q_arn = sqs.get_queue_attributes(QueueUrl=q_url, AttributeNames=["QueueArn"])["Attributes"]["QueueArn"]
        sns.subscribe(TopicArn=topic_arn, Protocol="sqs", Endpoint=q_arn)

        monkeypatch.setenv("AWS_DEFAULT_REGION", "us-east-1")
        monkeypatch.setenv("ORDERS_TABLE", "meridian-orders")
        monkeypatch.setenv("ORDER_EVENTS_TOPIC_ARN", topic_arn)
        yield ddb, sqs, q_url


def _event(method: str, sub: str = "user-123", body: dict | None = None, path_id: str | None = None):
    return {
        "httpMethod": method,
        "headers": {"X-Correlation-Id": "corr-test-1"},
        "requestContext": {"authorizer": {"claims": {"sub": sub}}},
        "pathParameters": {"id": path_id} if path_id else None,
        "body": json.dumps(body) if body is not None else None,
    }


def test_create_order_idempotent_and_worker_updates(aws_env):
    ddb, sqs, q_url = aws_env
    payload = {
        "idempotency_key": "idem-key-0001",
        "items": [{"sku": "SKU-1", "qty": 2, "unit_price_cents": 1500}],
    }
    resp = handler.lambda_handler(_event("POST", body=payload), None)
    assert resp["statusCode"] == 202
    order_id = json.loads(resp["body"])["order_id"]

    # Idempotent retry returns 202 with idempotent=True
    dup = handler.lambda_handler(_event("POST", body=payload), None)
    assert dup["statusCode"] == 202
    assert json.loads(dup["body"])["idempotent"] is True

    # Worker consumes SQS message and confirms order
    msgs = sqs.receive_message(QueueUrl=q_url, MaxNumberOfMessages=1)["Messages"]
    sqs_event = {"Records": [{"messageId": m["MessageId"], "body": m["Body"]} for m in msgs]}
    w_resp = worker.lambda_handler(sqs_event, None)
    assert w_resp == {"batchItemFailures": []}

    # Owner can fetch order and sees CONFIRMED
    get_resp = handler.lambda_handler(_event("GET", path_id=order_id), None)
    assert get_resp["statusCode"] == 200
    assert json.loads(get_resp["body"])["status"] == "CONFIRMED"

    # Another user gets 403
    forbidden = handler.lambda_handler(_event("GET", sub="other-user", path_id=order_id), None)
    assert forbidden["statusCode"] == 403


def test_invalid_payload_returns_400(aws_env):
    resp = handler.lambda_handler(_event("POST", body={"items": []}), None)
    assert resp["statusCode"] == 400


def test_worker_partial_batch_failure(aws_env):
    sqs_event = {
        "Records": [
            {"messageId": "bad-msg-1", "body": "{not-json"},
        ]
    }
    resp = worker.lambda_handler(sqs_event, None)
    assert resp == {"batchItemFailures": [{"itemIdentifier": "bad-msg-1"}]}
