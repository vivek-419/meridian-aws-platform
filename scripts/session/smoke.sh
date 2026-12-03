#!/usr/bin/env bash
set -euo pipefail

APP_URL="${1:?Usage: smoke.sh <APP_URL> [ALB_DNS]}"
ALB_DNS="${2:-}"

echo "==> Checking ${APP_URL}/api/health"
curl -fsS "${APP_URL}/api/health" | grep -q '"healthy"'

echo "==> Checking ${APP_URL}/api/catalog"
curl -fsS -D - -o /dev/null "${APP_URL}/api/catalog" | grep -qi "200"

if [ -n "$ALB_DNS" ]; then
  echo "==> Verifying direct ALB origin lock returns 403..."
  CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://${ALB_DNS}/api/healthz")
  if [ "$CODE" != "403" ]; then
    echo "FAIL: Expected 403 from direct ALB, got $CODE"
    exit 1
  fi
fi

echo "==> Smoke checks PASSED."
