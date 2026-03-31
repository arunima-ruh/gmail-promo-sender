#!/usr/bin/env bash
set -euo pipefail

# install-dependencies.sh — Install dependencies for gmail-promo-sender

echo "=== Installing Dependencies for Gmail Promo Sender ===" >&2
echo "" >&2

# === Python dependencies ===
echo "Installing Python dependencies..." >&2
pip3 install -r requirements.txt --quiet --no-warn-script-location

echo "  ✓ Python dependencies installed" >&2
echo "" >&2

# === Verify installations ===
echo "Verifying installations..." >&2

# Check Python packages
python3 -c "import psycopg2; import yaml" 2>/dev/null && echo "  ✓ psycopg2 and PyYAML available" >&2 || {
  echo "  ✗ Python packages not available" >&2
  exit 1
}

# Check binaries
for BIN in bash python3 curl jq; do
  command -v "${BIN}" >/dev/null 2>&1 && echo "  ✓ ${BIN}" >&2 || {
    echo "  ✗ ${BIN} not found (please install manually)" >&2
    exit 1
  }
done

echo "" >&2
echo "✓ All dependencies installed successfully!" >&2
