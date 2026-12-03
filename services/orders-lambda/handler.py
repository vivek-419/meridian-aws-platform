import json
import logging
import os
import time
import uuid
from decimal import Decimal
from pathlib import Path
from typing import Any

import boto3
from botocore.exceptions import ClientError

try:
    from jsonschema import ValidationError, validate
except ImportError:  # Fallback when deployed without third-party layer/bundle (APIGW model also validates)
    class ValidationError(ValueError):
        pass

    def validate(instance: Any, schema: dict[str, Any]) -> None:
        if not isinstance(instance, dict) or not instance.get("idempotency_key") or not instance.get("items"):
            raise ValidationError("idempotency_key and non-empty items are required")

logger = logging.getLogger("meridian.orders.api")
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))

SCHEMA = json.loads((Path(__file__).parent / "schema.json").read_text())


def _log(level: str, msg: str, correlation_id: str, **extra: Any) -> None:
    payload = {
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "level": level,
        "service": "orders-api",
        "correlation_id": correlation_id,
        "message": msg,
        **extra,
    }
    logger.log(getattr(logging, level, logging.INFO), json.dumps(payload))


def _json_default(obj: Any) -> Any:
    if isinstance(obj, Decimal):
        return int(obj) if obj % 1 == 0 else float(obj)
    raise TypeError(f"Object of type {type(obj).__name__} is not JSON serializable")


def _response(status: int, body: dict[str, Any], correlation_id: str) -> dict[str, Any]:
    return {
        "statusCode": status,
        "headers": {
            "Content-Type": "application/json",
            "X-Correlation-Id": correlation_id,
        },
        "body": json.dumps(body, default=_json_default),
    }


def _get_caller_sub(event: dict[str, Any]) -> str | None:
    claims = (
        event.get("requestContext", {})
        .get("authorizer", {})
        .get("claims", {})
    )
    return claims.get("sub")


def _dynamodb_table():
    table_name = os.environ["ORDERS_TABLE"]
    return boto3.resource("dynamodb").Table(table_name)


def _sns_client():
    return boto3.client("sns")


def lambda_handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    headers = event.get("headers") or {}
    correlation_id = (
        headers.get("X-Correlation-Id")
        or headers.get("x-correlation-id")
        or str(uuid.uuid4())
    )

    caller_sub = _get_caller_sub(event)
    if not caller_sub:
        _log("WARNING", "Missing Cognito sub claim", correlation_id)
        return _response(401, {"error": "Unauthorized"}, correlation_id)

    method = event.get("httpMethod", "")
    path_params = event.get("pathParameters") or {}

    if method == "POST":
        return _handle_create_order(event, caller_sub, correlation_id)
    if method == "GET" and path_params.get("id"):
        return _handle_get_order(path_params["id"], caller_sub, correlation_id)
    if method == "GET":
        return _handle_list_orders(caller_sub, correlation_id)

    return _response(405, {"error": "Method not allowed"}, correlation_id)


def _handle_create_order(
    event: dict[str, Any], caller_sub: str, correlation_id: str
) -> dict[str, Any]:
    try:
        body = json.loads(event.get("body") or "{}")
        validate(instance=body, schema=SCHEMA)
    except (json.JSONDecodeError, ValidationError) as exc:
        _log("WARNING", "Invalid order payload", correlation_id, detail=str(exc))
        return _response(400, {"error": "Invalid request payload", "detail": str(exc)}, correlation_id)

    idempotency_key = body["idempotency_key"]
    order_id = f"ord-{uuid.uuid5(uuid.NAMESPACE_URL, f'{caller_sub}:{idempotency_key}')}"
    total_cents = sum(i["qty"] * i["unit_price_cents"] for i in body["items"])
    now = int(time.time())

    item = {
        "order_id": order_id,
        "user_sub": caller_sub,
        "idempotency_key": body["idempotency_key"],
        "items": body["items"],
        "total_cents": total_cents,
        "status": "PENDING",
        "created_at": now,
        "updated_at": now,
        "correlation_id": correlation_id,
    }

    table = _dynamodb_table()
    try:
        table.put_item(
            Item=item,
            ConditionExpression="attribute_not_exists(order_id)",
        )
    except ClientError as exc:
        if exc.response["Error"]["Code"] == "ConditionalCheckFailedException":
            _log("INFO", "Idempotent duplicate order", correlation_id, order_id=order_id)
            return _response(202, {"order_id": order_id, "status": "PENDING", "idempotent": True}, correlation_id)
        raise

    topic_arn = os.environ["ORDER_EVENTS_TOPIC_ARN"]
    _sns_client().publish(
        TopicArn=topic_arn,
        Message=json.dumps(
            {
                "event_type": "order.created",
                "order_id": order_id,
                "user_sub": caller_sub,
                "items": body["items"],
                "total_cents": total_cents,
                "correlation_id": correlation_id,
            }
        ),
        MessageAttributes={
            "event_type": {"DataType": "String", "StringValue": "order.created"}
        },
    )

    _log("INFO", "Order accepted", correlation_id, order_id=order_id, total_cents=total_cents)
    return _response(202, {"order_id": order_id, "status": "PENDING"}, correlation_id)


def _handle_get_order(
    order_id: str, caller_sub: str, correlation_id: str
) -> dict[str, Any]:
    resp = _dynamodb_table().get_item(Key={"order_id": order_id})
    item = resp.get("Item")
    if not item:
        return _response(404, {"error": "Order not found"}, correlation_id)
    if item.get("user_sub") != caller_sub:
        _log("WARNING", "Forbidden order access attempt", correlation_id, order_id=order_id)
        return _response(403, {"error": "Forbidden"}, correlation_id)
    return _response(200, item, correlation_id)


def _handle_list_orders(caller_sub: str, correlation_id: str) -> dict[str, Any]:
    resp = _dynamodb_table().query(
        IndexName="user_sub-index",
        KeyConditionExpression="user_sub = :sub",
        ExpressionAttributeValues={":sub": caller_sub},
        Limit=50,
    )
    return _response(200, {"orders": resp.get("Items", [])}, correlation_id)
