# Meridian: Compliance-Ready, Zero-Downtime Web Platform on AWS with an AI Incident Analyst

> **Status:** Milestone 1 (Scaffold & Bootstrap) in progress.

## Architecture Overview

```
Browser (https://app.<DOMAIN>)
  │
  ▼
CloudFront (Security Headers, Caching, OAC)
  ├─ default, /_next/static/*   ──▶ S3 Frontend Bucket (Private, OAC)
  ├─ /api/orders*               ──▶ API Gateway (REST, Cognito Authorizer)
  │                                   ──▶ Orders Lambda (Canary) ──▶ SNS ──┬──▶ SQS Worker (+DLQ) ──▶ DynamoDB
  │                                                                         └──▶ SQS Reporting (+DLQ) ──▶ ECS Consumer ──▶ RDS
  └─ /api/catalog*, /api/reports* ──▶ ALB (origin.<DOMAIN>, X-Origin-Verify + Regional WAF)
                                        ──▶ ECS Fargate API (Blue/Green) ──▶ RDS Postgres (Isolated Subnets)
```

## Quick Start

- `make fmt` — Format Terraform configurations
- `make validate` — Run `terraform validate` across all stacks
- `make lint` — Run `terraform fmt -check`, `tflint`, `checkov`, and `shellcheck`
- `make test` — Run unit and integration tests

## Repository Structure

- `infra/` — Modular Terraform stacks (`bootstrap`, `foundation`, `serverless`, `edge`, `runtime`, `hybrid`, `modules`)
- `services/` — Application services (`api`, `orders-lambda`, `frontend`, `incident-analyst`)
- `observability/` — Grafana, Prometheus, Alertmanager, Loki, Tempo, Alloy, Vector, YACE
- `scripts/` — Operational automation (`ops/`) and ephemeral session lifecycle (`session/`)
- `docs/` — Architecture, threat model, ADRs (`decisions/`), runbooks, postmortems, and compliance mappings

