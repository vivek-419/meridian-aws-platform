import json
import logging
import os
import signal
import sys
from typing import Any

import boto3
from sqlalchemy.orm import Session

from api.db import get_session_local
from api.models import SalesSummary

logger = logging.getLogger("meridian.consumer")
logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))

_RUNNING = True


def _handle_signal(signum, frame):
    global _RUNNING
    _RUNNING = False


def process_message(body_str: str, db: Session) -> None:
    payload: dict[str, Any] = json.loads(body_str)
    if "Message" in payload and isinstance(payload["Message"], str):
        payload = json.loads(payload["Message"])

    for item in payload.get("items", []):
        sku = item["sku"]
        qty = int(item["qty"])
        revenue = qty * int(item["unit_price_cents"])

        row = db.get(SalesSummary, sku)
        if row:
            row.total_qty += qty
            row.total_revenue_cents += revenue
        else:
            db.add(SalesSummary(sku=sku, total_qty=qty, total_revenue_cents=revenue))
    db.commit()


def run_once(sqs_client, queue_url: str) -> int:
    resp = sqs_client.receive_message(
        QueueUrl=queue_url,
        MaxNumberOfMessages=10,
        WaitTimeSeconds=10,
    )
    messages = resp.get("Messages", [])
    if not messages:
        return 0

    SessionLocal = get_session_local()
    processed = 0
    for msg in messages:
        db = SessionLocal()
        try:
            process_message(msg["Body"], db)
            sqs_client.delete_message(QueueUrl=queue_url, ReceiptHandle=msg["ReceiptHandle"])
            processed += 1
        except Exception as exc:
            db.rollback()
            logger.error(json.dumps({"event": "consumer_error", "error": str(exc)}))
        finally:
            db.close()
    return processed


def main() -> None:
    signal.signal(signal.SIGTERM, _handle_signal)
    signal.signal(signal.SIGINT, _handle_signal)

    queue_url = os.environ["REPORTING_QUEUE_URL"]
    sqs = boto3.client("sqs", region_name=os.getenv("AWS_REGION", "us-east-1"))
    logger.info(json.dumps({"event": "consumer_started", "queue_url": queue_url}))

    while _RUNNING:
        run_once(sqs, queue_url)

    logger.info(json.dumps({"event": "consumer_stopped"}))
    sys.exit(0)


if __name__ == "__main__":
    main()
