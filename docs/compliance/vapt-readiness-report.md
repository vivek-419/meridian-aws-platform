# Meridian VAPT Readiness Report

## Scope
- **Infrastructure:** `infra/bootstrap`, `infra/foundation`, `infra/serverless`, `infra/runtime`, `infra/edge`
- **Applications:** `services/orders-lambda`, `services/api`, `services/frontend`, `services/incident-analyst`

## Automated Pre-Deploy Checks (Local & CI)
- **Terraform Checkov + TFLint:** Enforced on every PR via `.github/workflows/pr.yml`.
- **Trivy Filesystem Scan:** Upgraded Next.js (`15.2.4` → `15.5.29`) to remediate CVEs before static export.
- **Prowler CIS 2.0:** Configured in `.github/workflows/security-scan.yml` via read-only `meridian-gh-scan` OIDC role.

## Accepted Demo Cost-Guardrail Risks (Documented)
| Finding | Reason Accepted in Demo | Production Remediation |
|---|---|---|
| Single NAT Gateway | Meets $20–30 total demo budget | One NAT Gateway per AZ |
| Single-AZ RDS (`db.t4g.micro`) | Meets $20–30 total demo budget | Enable `multi_az = true` + deletion protection |
| Regional WAF only (no CloudFront WAF) | Avoids extra CloudFront WAF monthly fee | Attach WAFv2 `CLOUDFRONT` scope ACL |
