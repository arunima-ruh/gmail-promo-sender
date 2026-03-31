#!/usr/bin/env bash
set -euo pipefail

# check-environment.sh — Validate environment for gmail-promo-sender

echo "=== Environment Validation for Gmail Promo Sender ===" >&2
echo "" >&2

ERRORS=0

# === Check required binaries ===
echo "Checking required binaries..." >&2
for BIN in bash python3 curl jq; do
  if command -v "${BIN}" >/dev/null 2>&1; then
    echo "  ✓ ${BIN}" >&2
  else
    echo "  ✗ ${BIN} — NOT FOUND" >&2
    ERRORS=$((ERRORS + 1))
  fi
done
echo "" >&2

# === Check required environment variables ===
echo "Checking required environment variables..." >&2

# Data Ingestion Service
for VAR in DATA_INGESTION_BASE_URL DATA_INGESTION_ORG_ID DATA_INGESTION_AGENT_ID; do
  if [ -n "${!VAR:-}" ]; then
    echo "  ✓ ${VAR}" >&2
  else
    echo "  ✗ ${VAR} — NOT SET" >&2
    ERRORS=$((ERRORS + 1))
  fi
done

# Google Sheets
for VAR in GOOGLE_SHEET_ID GOOGLE_SERVICE_ACCOUNT_JSON; do
  if [ -n "${!VAR:-}" ]; then
    echo "  ✓ ${VAR}" >&2
  else
    echo "  ✗ ${VAR} — NOT SET" >&2
    ERRORS=$((ERRORS + 1))
  fi
done

# Gmail SMTP
for VAR in SMTP_HOST SMTP_PORT SMTP_USERNAME SMTP_PASSWORD; do
  if [ -n "${!VAR:-}" ]; then
    echo "  ✓ ${VAR}" >&2
  else
    echo "  ✗ ${VAR} — NOT SET" >&2
    ERRORS=$((ERRORS + 1))
  fi
done

# Report delivery
if [ -n "${REPORT_EMAIL:-}" ]; then
  echo "  ✓ REPORT_EMAIL" >&2
else
  echo "  ⚠ REPORT_EMAIL — NOT SET (reports won't be emailed)" >&2
fi

echo "" >&2

# === Check data ingestion service connectivity ===
echo "Checking data ingestion service connectivity..." >&2
if [ -n "${DATA_INGESTION_BASE_URL:-}" ]; then
  if curl -sf "${DATA_INGESTION_BASE_URL}/health" >/dev/null 2>&1; then
    echo "  ✓ Data ingestion service is reachable" >&2
  else
    echo "  ✗ Data ingestion service is NOT reachable" >&2
    echo "    URL: ${DATA_INGESTION_BASE_URL}" >&2
    ERRORS=$((ERRORS + 1))
  fi
fi
echo "" >&2

# === Summary ===
if [ "${ERRORS}" -eq 0 ]; then
  echo "✓ All checks passed! Environment is ready." >&2
  exit 0
else
  echo "✗ ${ERRORS} error(s) found. Fix the issues above before running." >&2
  exit 1
fi
