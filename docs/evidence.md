# Meridian: Live Proof & Verification Evidence

## Automated Tests & Live Smoke Checks

| Suite | Result | Details |
|---|---|---|
| Orders Lambda (`pytest` + `moto`) | **3 passed** | Idempotent order creation, schema validation, partial-batch SQS worker |
| FastAPI + Consumer (`pytest`) | **3 passed** | `/api/health`, `/api/catalog` cache headers, SQS sales summary aggregation |
| AI Incident Analyst Evals (`pytest`) | **5 passed** | 5 incident fixtures including prompt-injection defense |
| Ops Automation Scripts (`pytest` + `moto`) | **2 passed** | Security group audit (`0.0.0.0/0`), dry-run idle EBS/EIP cleanup |
| Next.js Static Export (`next build`) | **Passed** | Static export (`output: "export"`) + ESLint + TypeScript |
| Live Edge & Origin-Lock (`smoke.sh`) | **Passed** | `https://d2fiqdgkby1kh1.cloudfront.net` (`/api/health` 200, `/api/catalog` 200, direct ALB blocked) |

---

## Live AWS & Application Screenshots

### 1. Live Web Application (`https://d2fiqdgkby1kh1.cloudfront.net`)
Next.js static frontend served from private S3 via CloudFront OAC, displaying live catalog items from RDS Postgres through ECS Fargate.
![Live Meridian Frontend](screenshots/01-live-app.jpg)

### 2. CloudFront Distribution (`E2SN1FDZS5LLBW`)
HTTPS edge with HTTP/2 & HTTP/3, Security Headers Policy, OAC to S3, and origin routing to API Gateway & ALB.
![CloudFront Distribution](screenshots/02-cloudfront.jpg)

### 3. ECS Fargate Cluster (`meridian-cluster`)
Zero-downtime container services (`meridian-api` 2/2 running, `meridian-consumer` 1/1 running) in private subnets.
![ECS Cluster](screenshots/03-ecs-cluster.jpg)

### 4. RDS PostgreSQL (`meridian-pg`)
`db.t4g.micro` in isolated subnets with KMS encryption, forced SSL (`rds.force_ssl=1`), and Secrets Manager password rotation.
![RDS Postgres](screenshots/04-rds-postgres.jpg)

### 5. AWS Lambda Functions
`meridian-orders-api`, `meridian-orders-worker`, and `meridian-incident-analyst` (Python 3.12).
![Lambda Functions](screenshots/05-lambda-functions.jpg)

### 6. 3-Tier VPC (`vpc-0b14d31c35678a39c` · `10.0.0.0/16`)
Public, private, and isolated subnets across 2 AZs, single NAT Gateway, and free S3/DynamoDB gateway endpoints.
![VPC Network](screenshots/06-vpc-network.jpg)

### 7. Private Monitoring Host (`meridian-monitoring`)
`t3.micro` in private subnet (`10.0.10.14`), no public IP, IMDSv2 required, SSM-only access.
![Monitoring EC2](screenshots/07-monitoring-ec2.jpg)
