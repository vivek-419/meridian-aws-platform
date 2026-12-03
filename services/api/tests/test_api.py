import json
import os

import boto3
import pytest
from fastapi.testclient import TestClient
from moto import mock_aws

from api.auth import verify_cognito_token
from api.consumer import process_message
from api.db import Base, get_engine, get_session_local
from api.main import app
from api.models import Product


@pytest.fixture
def client(tmp_path, monkeypatch):
    db_file = tmp_path / "test.db"
    monkeypatch.setenv("DATABASE_URL", f"sqlite:///{db_file}")
    get_engine.cache_clear()

    engine = get_engine()
    Base.metadata.create_all(bind=engine)
    db = get_session_local()()
    db.add(Product(sku="MED-KIT-01", name="Sterile Kit", category="Medical", unit_price_cents=4500))
    db.commit()
    db.close()

    app.dependency_overrides[verify_cognito_token] = lambda: {"sub": "test-user-1"}
    with TestClient(app) as c:
        yield c
    app.dependency_overrides.clear()


def test_health_and_version(client):
    assert client.get("/api/healthz").status_code == 200
    assert client.get("/api/health").json()["database"] == "connected"
    assert "version" in client.get("/api/version").json()


def test_catalog_cacheable(client):
    resp = client.get("/api/catalog")
    assert resp.status_code == 200
    assert "max-age=60" in resp.headers.get("cache-control", "")
    assert len(resp.json()["items"]) == 1


def test_consumer_and_sales_report(client):
    db = get_session_local()()
    sns_msg = json.dumps(
        {
            "Message": json.dumps(
                {
                    "event_type": "order.created",
                    "items": [{"sku": "MED-KIT-01", "qty": 3, "unit_price_cents": 4500}],
                }
            )
        }
    )
    process_message(sns_msg, db)
    db.close()

    resp = client.get("/api/reports/sales")
    assert resp.status_code == 200
    summaries = resp.json()["summaries"]
    assert summaries[0]["sku"] == "MED-KIT-01"
    assert summaries[0]["total_qty"] == 3
    assert summaries[0]["total_revenue_cents"] == 13500
