# Meridian: Compliance-Ready, Zero-Downtime Web Platform on AWS with an AI Incident Analyst

```
Browser (https://<cloudfront-domain>)
  │
  ▼
CloudFront (Security Headers Policy, Caching, OAC)
  ├─ default, /_next/static/*   ──▶ S3 Frontend Bucket (Private, OAC)
  ├─ /api/orders*               ──▶ API Gateway (REST, Cognito Authorizer)
  │                                   ──▶ Orders Lambda ──▶ SNS ──┬──▶ SQS Worker (+DLQ) ──▶ DynamoDB
  │                                                               └──▶ SQS Reporting (+DLQ) ──▶ ECS Consumer ──▶ RDS
  └─ /api/catalog*, /api/reports* ──▶ ALB (X-Origin-Verify + Regional WAFv2)
                                        ──▶ ECS Fargate API (Auto Scaling 2–4) ──▶ RDS Postgres (Isolated Subnets)
```

## Key Capabilities
- **Hybrid Serverless + Container Architecture:** Event-driven order intake (API Gateway + Lambda + SNS/SQS + DynamoDB) paired with FastAPI on ECS Fargate + RDS Postgres in isolated subnets.
- **Zero-Trust Edge & Origin Lock:** Private S3 via CloudFront OAC; ALB only accepts CloudFront prefix list IPs + `X-Origin-Verify` secret from Secrets Manager (direct ALB requests return `403`).
- **CI/CD with GitHub Actions OIDC:** No static AWS keys; PR lint/security gates (`tflint`, `checkov`, `trivy`, `pytest`), plus automated deploy & rollback workflows.
- **Observability:** Grafana, Prometheus, Loki, Tempo, Grafana Alloy (OTLP), Vector, and YACE on a private SSM-only monitoring host with SLO burn-rate alerts.
- **AI Incident Analyst:** Bedrock-powered read-only Lambda triggered by SNS alerts, protected against prompt injection, outputting structured Markdown RCAs to S3 & SNS.

## Quick Commands
- **Start ephemeral runtime:** `./scripts/session/up.sh`
- **Smoke test:** `./scripts/session/smoke.sh <APP_URL> [ALB_DNS]`
- **Tear down ephemeral runtime (cost guardrail):** `./scripts/session/down.sh`
- **Run all Python unit tests & evals:**
  - `PYTHONPATH=services/orders-lambda .venv/bin/pytest services/orders-lambda/tests -v`
  - `PYTHONPATH=services/api .venv/bin/pytest services/api/tests -v`
  - `PYTHONPATH=services/incident-analyst .venv/bin/pytest services/incident-analyst/evals -v`
  - `PYTHONPATH=scripts/ops .venv/bin/pytest scripts/ops/tests -v`
