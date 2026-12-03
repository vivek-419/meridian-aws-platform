import json
import logging
import os
import random
import time
from contextlib import asynccontextmanager
from typing import Any

from fastapi import Depends, FastAPI, HTTPException, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.orm import Session

from api.auth import verify_cognito_token
from api.db import Base, get_db, get_engine, get_session_local
from api.models import Product, SalesSummary

logger = logging.getLogger("meridian.api")
logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))


@asynccontextmanager
async def lifespan(_app: FastAPI):
    # Ensure schema & initial catalog seed exist (useful after ephemeral runtime rebuilds)
    engine = get_engine()
    Base.metadata.create_all(bind=engine)
    db = get_session_local()()
    try:
        if db.query(Product).count() == 0:
            db.add_all(
                [
                    Product(sku="MED-KIT-01", name="Sterile Compliance Kit A", category="Medical", unit_price_cents=4500),
                    Product(sku="MED-KIT-02", name="Cold-Chain Sensor Pack", category="Logistics", unit_price_cents=12900),
                    Product(sku="AUDIT-LOG-01", name="Tamper-Evident Seal Bundle", category="Compliance", unit_price_cents=2900),
                ]
            )
            db.commit()
    finally:
        db.close()
    yield


app = FastAPI(title="Meridian Catalog & Reports API", version=os.getenv("GIT_SHA", "dev"), lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=os.getenv("CORS_ORIGINS", "http://localhost:3000").split(","),
    allow_methods=["GET", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "X-Correlation-Id"],
)


def _configure_otel(fastapi_app: FastAPI) -> None:
    endpoint = os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT", "").strip()
    if not endpoint:
        return
    from opentelemetry import trace
    from opentelemetry.exporter.otlp.proto.grpc.trace_exporter import OTLPSpanExporter
    from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
    from opentelemetry.sdk.resources import Resource
    from opentelemetry.sdk.trace import TracerProvider
    from opentelemetry.sdk.trace.export import BatchSpanProcessor

    resource = Resource.create({"service.name": "meridian-api"})
    provider = TracerProvider(resource=resource)
    provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter(endpoint=endpoint, insecure=True)))
    trace.set_tracer_provider(provider)
    FastAPIInstrumentor.instrument_app(fastapi_app)


_configure_otel(app)


@app.middleware("http")
async def chaos_and_logging_middleware(request: Request, call_next):
    # Chaos injection feature flags (used in M13 chaos drills)
    latency_ms = int(os.getenv("CHAOS_LATENCY_MS", "0"))
    if latency_ms > 0 and request.url.path not in ("/api/healthz", "/api/version"):
        time.sleep(latency_ms / 1000.0)

    error_rate = float(os.getenv("CHAOS_ERROR_RATE", "0"))
    if error_rate > 0 and request.url.path not in ("/api/healthz", "/api/version"):
        if random.random() < error_rate:
            raise HTTPException(status_code=503, detail="Chaos fault injected")

    start = time.time()
    response = await call_next(request)
    duration_ms = round((time.time() - start) * 1000, 2)
    logger.info(
        json.dumps(
            {
                "service": "meridian-api",
                "method": request.method,
                "path": request.url.path,
                "status": response.status_code,
                "duration_ms": duration_ms,
            }
        )
    )
    return response


@app.get("/api/healthz")
def healthz() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/api/health")
def health(db: Session = Depends(get_db)) -> dict[str, str]:
    db.execute(text("SELECT 1"))
    return {"status": "healthy", "database": "connected"}


@app.get("/api/version")
def version() -> dict[str, str]:
    return {"version": os.getenv("GIT_SHA", "dev")}


@app.get("/api/catalog")
def get_catalog(response: Response, db: Session = Depends(get_db)) -> dict[str, Any]:
    response.headers["Cache-Control"] = "public, max-age=60"
    products = db.query(Product).order_by(Product.sku).all()
    return {
        "items": [
            {
                "sku": p.sku,
                "name": p.name,
                "category": p.category,
                "unit_price_cents": p.unit_price_cents,
            }
            for p in products
        ]
    }


@app.get("/api/reports/sales")
def get_sales_report(
    claims: dict[str, Any] = Depends(verify_cognito_token),
    db: Session = Depends(get_db),
) -> dict[str, Any]:
    rows = db.query(SalesSummary).order_by(SalesSummary.sku).all()
    return {
        "requested_by": claims.get("sub"),
        "summaries": [
            {
                "sku": r.sku,
                "total_qty": r.total_qty,
                "total_revenue_cents": r.total_revenue_cents,
            }
            for r in rows
        ],
    }
