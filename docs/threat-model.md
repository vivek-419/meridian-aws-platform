# Meridian Threat Model (STRIDE)

## Trust Boundaries
1. **Internet → CloudFront:** Public TLS edge; security headers and caching enforced.
2. **CloudFront → API Gateway / ALB:** Regional WAFv2 inspection; ALB enforces CloudFront managed prefix list + `X-Origin-Verify` secret header (direct ALB requests return `403`).
3. **Private Subnets → Isolated Subnets (RDS):** Only ECS task security group may connect to Postgres on `5432` with `rds.force_ssl = 1`.
4. **Alerts → AI Incident Analyst:** Telemetry from logs/metrics is wrapped in `<UNTRUSTED_TELEMETRY>` delimiters; the analyst has **zero** write-capable tools.

## STRIDE Matrix

| Threat | Target | Mitigation |
|---|---|---|
| **Spoofing** | API & Orders | Cognito User Pool (PKCE + JWKS RS256 verification), `X-Origin-Verify` ALB header |
| **Tampering** | State & Data | KMS encryption at rest, TLS 1.2+ in transit, immutable ECR tags, CloudTrail log validation |
| **Repudiation** | Admin/User actions | CloudTrail multi-region audit log + API Gateway/ECS structured JSON logs |
| **Information Disclosure** | S3, RDS, Secrets | S3 Block Public Access + OAC, RDS in isolated subnets, Secrets Manager |
| **Denial of Service** | Public endpoints | CloudFront edge, Regional WAFv2 rate-limiting (1000 req/5m/IP), API GW throttling, ECS auto-scaling (max 4) |
| **Elevation of Privilege** | CI/CD & Analyst | GitHub OIDC scoped to `main` + `production`; Analyst Lambda has read-only IAM + no write tools |
