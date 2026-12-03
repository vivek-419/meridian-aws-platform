# Meridian: Compliance-Ready AWS Platform with AI Incident Analyst

**Meridian** is a production-grade, cost-guarded AWS platform built around a regulated-retail ordering application. It combines serverless and containerized microservices, zero-trust edge/origin locking, passwordless GitHub OIDC CI/CD, full-stack observability, and a read-only AI Incident Analyst.

---

## Architecture

```mermaid
flowchart LR
  User(["Browser (HTTPS)"]) --> CF["CloudFront CDN + Security Headers"]

  CF -->|"default, /_next/static/*"| S3[("S3 Frontend (Private, OAC)")]
  CF -->|"/api/orders*"| APIGW["API Gateway (Cognito Auth)"]
  CF -->|"/api/catalog*, /api/reports*"| ALB["ALB (X-Origin-Verify + WAFv2)"]

  APIGW --> OrdLambda["Orders Lambda"] --> DDB[("DynamoDB")]
  OrdLambda --> SNS["SNS order-events"]
  SNS --> SQSW["SQS Worker (+DLQ)"] --> WorkLambda["Worker Lambda"] --> DDB
  SNS --> SQSR["SQS Reporting (+DLQ)"] --> Consumer["ECS Consumer"] --> RDS[("RDS Postgres (Isolated)")]

  ALB --> ECS["ECS Fargate API (2-4 tasks)"] --> RDS
```

## Observability & AI Incident Analyst Flow

```mermaid
flowchart LR
  AWS["CloudWatch + App OTLP"] --> Mon["Monitoring Host (Grafana, Prometheus, Loki, Tempo, Alloy, YACE)"]
  Mon --> Alerts["SNS meridian-alerts"]
  CW["CloudWatch Alarms"] --> Alerts
  Alerts --> Analyst["AI Incident Analyst Lambda (Bedrock, Read-Only Tools)"]
  Analyst --> RCA[("S3 RCA Drafts + SNS Email")]
```

---

## Core Engineering Highlights

- **Defense-in-Depth Networking:** 3-tier VPC (`10.0.0.0/16`, 2 AZs: public, private, isolated). Private S3 via CloudFront OAC; ALB accepts only CloudFront's managed prefix list **and** a Secrets Manager `X-Origin-Verify` header (direct ALB access is blocked).
- **Passwordless CI/CD (OIDC):** GitHub Actions assumes scoped IAM roles (`meridian-gh-plan`, `meridian-gh-deploy`, `meridian-gh-scan`) with zero static AWS keys, enforcing `tflint`, `checkov`, `trivy`, `ruff`, and immutable ECR image tags (`${GITHUB_SHA}-${GITHUB_RUN_NUMBER}`).
- **Hybrid Compute & Messaging:** Serverless order intake (API Gateway + Lambda + DynamoDB + SNS/SQS with DLQs) paired with FastAPI + Alembic + SQS consumer on ECS Fargate + RDS Postgres (`rds.force_ssl = 1`).
- **Observability & AI Incident Analyst:** Grafana, Prometheus, Loki, Tempo, Alloy, Vector, and YACE with SLO burn-rate alerts. On alert, a read-only Bedrock Lambda investigates logs/metrics/ECS/deployments with `<UNTRUSTED_TELEMETRY>` prompt-injection delimiters and writes Markdown RCAs.
- **Cost Guardrails:** Persistent stacks (`foundation`, `serverless`, `edge`) cost ~$2–4/month; ephemeral `runtime/` tears down cleanly via `./scripts/session/down.sh`.

---

## Repository Layout

| Path | Purpose |
|---|---|
| `infra/` | Modular Terraform stacks (`bootstrap`, `foundation`, `serverless`, `runtime`, `edge`) |
| `services/` | `frontend` (Next.js), `api` (FastAPI + consumer), `orders-lambda`, `incident-analyst` |
| `observability/` | Docker Compose stack, Grafana dashboards, Prometheus SLO rules, YACE/Alloy configs |
| `.github/workflows/` | `pr.yml`, `deploy-api.yml`, `deploy-frontend.yml`, `deploy-serverless.yml`, `rollback.yml`, `security-scan.yml` |
| `scripts/` | `session/` (`up.sh`, `down.sh`, `smoke.sh`) and `ops/` (`sg_audit.py`, `idle_cleanup.py`) |
| `docs/` | Threat model, compliance mappings, ADRs, and screenshot proof |

---

## Quick Commands

```bash
# Start / stop ephemeral runtime stack
./scripts/session/up.sh
./scripts/session/down.sh

# Live smoke test
./scripts/session/smoke.sh "$(terraform -chdir=infra/edge output -raw app_url)" "$(terraform -chdir=infra/runtime output -raw alb_dns_name)"

# Run all local test & eval suites
PYTHONPATH=services/orders-lambda .venv/bin/pytest services/orders-lambda/tests -v
PYTHONPATH=services/api .venv/bin/pytest services/api/tests -v
PYTHONPATH=services/incident-analyst .venv/bin/pytest services/incident-analyst/evals -v
PYTHONPATH=scripts/ops .venv/bin/pytest scripts/ops/tests -v
```

---

## Verification, Compliance & Proof

- **[Live Proof & Screenshots](docs/evidence.md)** *(7 live AWS & app screenshots + test results)*
- **[Threat Model (STRIDE)](docs/threat-model.md)**
- **[Compliance Control Mapping (CIS / ISO 27001 / OWASP ASVS)](docs/compliance/control-mapping.md)**
- **[VAPT Readiness Report](docs/compliance/vapt-readiness-report.md)**
