#!/usr/bin/env bash
set -euo pipefail

echo "==> Applying ephemeral runtime stack..."
terraform -chdir=infra/runtime init -reconfigure
terraform -chdir=infra/runtime apply

echo "==> Runtime stack is UP. Remember to run ./scripts/session/down.sh when finished."
