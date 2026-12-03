# ADR 0001: Terraform State Backend, Native Lockfile, and GitHub OIDC

- **Status:** Accepted
- **Date:** 2026-12-03

## Context

Meridian manages multiple Terraform stacks (`bootstrap`, `foundation`, `serverless`, `edge`, `runtime`, `hybrid`) and deploys from GitHub Actions. We need:
1. Safe remote state locking without extra monthly-billed resources where avoidable.
2. Passwordless CI/CD authentication to AWS without storing long-lived IAM access keys in GitHub Secrets.

## Decision

1. **S3 Backend with Native Lockfile (`use_lockfile = true`):**
   - We are running Terraform `1.17.2`, which natively supports S3 object-lock-based state locking via `use_lockfile = true` (introduced in Terraform 1.10).
   - This eliminates the need for a separate DynamoDB state-lock table.
   - `infra/bootstrap/` uses local state for its initial creation (or can be migrated to S3 after the bucket is created). All downstream stacks use `backend "s3"` with `encrypt = true` and `use_lockfile = true`.
2. **GitHub Actions OIDC Provider + Scoped Roles:**
   - Created an `aws_iam_openid_connect_provider` for `https://token.actions.githubusercontent.com`.
   - Three least-privilege roles are scoped to `repo:vivek-419/meridian-aws-platform:*`:
     - `meridian-gh-plan`: Read-only access for PR plans.
     - `meridian-gh-deploy`: Restricted to `refs/heads/main` and `environment:production` for deployments (ECR, ECS, CodeDeploy, Lambda, S3 frontend, CloudFront invalidation).
     - `meridian-gh-scan`: Read-only / security audit access for Prowler scans.

## Consequences

- Zero long-lived AWS credentials in GitHub.
- State locking works natively in S3 without managing a DynamoDB lock table.
- All Terraform versions in local dev and CI must be `>= 1.10` (pinned to `1.17.2` in `.github/workflows/pr.yml` and `versions.tf`).
