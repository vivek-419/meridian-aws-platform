#!/usr/bin/env bash
set -euo pipefail

if [ -d "infra/hybrid/.terraform" ]; then
  echo "==> Destroying hybrid stack first..."
  terraform -chdir=infra/hybrid destroy -auto-approve || true
fi

echo "==> Scaling ECS services to 0 to drain ENIs..."
for svc in meridian-api meridian-consumer; do
  aws ecs update-service --cluster meridian-cluster --service "$svc" --desired-count 0 >/dev/null 2>&1 || true
done
aws ecs wait services-stable --cluster meridian-cluster --services meridian-api meridian-consumer >/dev/null 2>&1 || true

echo "==> Destroying runtime stack..."
terraform -chdir=infra/runtime destroy
