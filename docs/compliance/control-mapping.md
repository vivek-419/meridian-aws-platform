# Meridian Compliance Readiness Mapping

> **Disclaimer:** This document maps implemented technical controls to industry frameworks for VAPT and audit readiness. It does **not** constitute formal certification or compliance attestation.

| Control Area | Meridian Implementation | CIS AWS Foundations | ISO 27001:2022 Annex A | OWASP ASVS |
|---|---|---|---|---|
| Identity & MFA | Cognito optional TOTP MFA, 12-char password policy; GitHub OIDC (no static keys) | 1.5, 1.10, 1.16 | A.5.17, A.8.5 | V2.1, V2.8 |
| Network Segmentation | 3-tier VPC (public/private/isolated), SG-to-SG rules, ALB origin lock (`X-Origin-Verify`) | 5.1, 5.2, 5.3 | A.8.20, A.8.22 | V1.1 |
| Encryption at Rest | Shared KMS CMK (`alias/meridian-data`) on S3, RDS, DynamoDB, SQS, SNS, ECR, CloudWatch | 2.1.1, 2.2.1, 2.3.1 | A.8.24 | V6.2 |
| Encryption in Transit | CloudFront HTTPS redirect, TLS 1.2+, `rds.force_ssl=1`, S3 `aws:SecureTransport` deny | 2.1.2 | A.8.24 | V9.1 |
| Audit Logging | Multi-region CloudTrail + log validation, VPC Flow Logs to S3, WAF & API GW logs | 3.1, 3.2, 3.9 | A.8.15 | V7.1 |
| Vulnerability & Edge Defense | Regional WAFv2 (Common + SQLi + Rate limit), ECR scan-on-push, Trivy + Checkov + Prowler | — | A.8.8 | V14.2 |
