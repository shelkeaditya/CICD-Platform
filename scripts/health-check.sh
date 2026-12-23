#!/usr/bin/env bash
# Health check script for cicd-platform.
# Usage: ./scripts/health-check.sh [URL] [TIMEOUT]
# Default URL: http://localhost:5000/health

set -euo pipefail

URL="${1:-http://localhost:5000/health}"
TIMEOUT="${2:-10}"

echo "Checking health at ${URL} (timeout: ${TIMEOUT}s)"

if curl -sf --max-time "${TIMEOUT}" "${URL}" > /dev/null 2>&1; then
    echo "HEALTHY: ${URL} returned 200 OK"
    exit 0
else
    echo "UNHEALTHY: ${URL} is not reachable"
    exit 1
fi