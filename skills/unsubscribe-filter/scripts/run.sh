#!/usr/bin/env bash
set -euo pipefail

# === Environment validation ===
: "${RUN_ID:?ERROR: RUN_ID not set}"
: "${DATA_INGESTION_BASE_URL:?ERROR: DATA_INGESTION_BASE_URL not set}"
: "${DATA_INGESTION_ORG_ID:?ERROR: DATA_INGESTION_ORG_ID not set}"
: "${DATA_INGESTION_AGENT_ID:?ERROR: DATA_INGESTION_AGENT_ID not set}"

# === File paths ===
INPUT_FILE="/tmp/sheets-reader_${RUN_ID}.json"
OUTPUT_FILE="/tmp/filtered-recipients_${RUN_ID}.json"
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# === Input validation ===
[ -s "${INPUT_FILE}" ] || { echo "ERROR: Input missing: ${INPUT_FILE}"; exit 1; }

# === Fetch unsubscribe list ===
echo "Fetching unsubscribe list from database..." >&2

UNSUBSCRIBES_JSON=$(python3 "${PROJECT_ROOT}/scripts/data_writer.py" query \
  --table result_unsubscribes \
  --limit 10000 2>/dev/null || echo "[]")

# === Filter logic ===
python3 - <<'PYTHON'
import json
import sys
import os

# Read inputs
with open(os.environ["INPUT_FILE"]) as f:
    recipients = json.load(f)

# Parse unsubscribes
unsubscribes_raw = os.environ.get("UNSUBSCRIBES_JSON", "[]")
try:
    unsubscribes = json.loads(unsubscribes_raw)
except json.JSONDecodeError:
    unsubscribes = []

# Build unsubscribe set
unsubscribe_emails = {u.get("email_address", "").lower() for u in unsubscribes if u.get("email_address")}

# Filter recipients
filtered = [
    r for r in recipients
    if r.get("Email", "").lower() not in unsubscribe_emails
]

# Write output
with open(os.environ["OUTPUT_FILE"], "w") as f:
    json.dump(filtered, f)

# Report
skipped = len(recipients) - len(filtered)
print(f"Filtered {len(filtered)} recipients ({skipped} unsubscribed)", file=sys.stderr)
PYTHON

# === Output validation ===
[ -s "${OUTPUT_FILE}" ] || { echo "ERROR: Output empty: ${OUTPUT_FILE}"; exit 1; }

echo "OK: unsubscribe-filter complete" >&2
