import json
import logging
import os
import time
from typing import Any

import boto3

logger = logging.getLogger("meridian.orders.worker")
logger.setLevel(os.getenv("LOG_LEVEL", "INFO"))


def _log(level: str, msg: str, correlation_id: str, **extra: Any) -> None:
    payload = {
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "level": level,
        "service": "orders-worker",
        "correlation_id": correlation_id,
        "message": msg,
        **extra,
    }
    logger.log(getattr(logging, level, logging.INFO), json.dumps(payload))


def lambda_handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    table = boto3.resource("dynamodb").Table(os.environ["ORDERS_TABLE"])
    failures: list[dict[str, str]] = []

    for record in event.get("Records", []):
        msg_id = record["messageId"]
        correlation_id = msg_id
        try:
            body = json.loads(record["body"])
            # Unwrap SNS envelope if present
            if "Message" in body and isinstance(body["Message"], str):
                body = json.loads(body["Message"])

            correlation_id = body.get("correlation_id", msg_id)
            order_id = body["order_id"]
            total_cents = int(body.get("total_cents", 0))

            # Stub fraud/compliance check
            new_status = "REVIEW_REQUIRED" if total_cents > 500_000 else "CONFIRMED"

            table.update_item(
                Key={"order_id": order_id},
                UpdateExpression="SET #s = :s, updated_at = :u",
                ExpressionAttributeNames={"#s": "status"},
                ExpressionAttributeValues={
                    ":s": new_status,
                    ":u": int(time.time()),
                },
            )
            _log("INFO", "Order processed", correlation_id, order_id=order_id, status=new_status)
        except Exception as exc:
            _log("ERROR", "Failed processing SQS record", correlation_id, message_id=msg_id, error=str(exc))
            failures.append({"itemIdentifier": msg_id})

    return {"batchItemFailures": failures}
