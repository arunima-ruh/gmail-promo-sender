#!/usr/bin/env bash
set -euo pipefail

# === Environment validation ===
: "${RUN_ID:?ERROR: RUN_ID not set}"
: "${DATA_INGESTION_BASE_URL:?ERROR: DATA_INGESTION_BASE_URL not set}"
: "${DATA_INGESTION_ORG_ID:?ERROR: DATA_INGESTION_ORG_ID not set}"
: "${DATA_INGESTION_AGENT_ID:?ERROR: DATA_INGESTION_AGENT_ID not set}"

# === File paths ===
INPUT_FILE="/tmp/delivery-results_${RUN_ID}.json"
OUTPUT_FILE="/tmp/campaign-report_${RUN_ID}.txt"
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# === Input validation ===
[ -s "${INPUT_FILE}" ] || { echo "ERROR: Input missing: ${INPUT_FILE}"; exit 1; }

# === Generate report and stats ===
python3 - <<'PYTHON'
import json
import sys
import os
from datetime import datetime
from collections import defaultdict

# Read delivery results
with open(os.environ["INPUT_FILE"]) as f:
    deliveries = json.load(f)

if not deliveries:
    print("ERROR: No delivery results to report", file=sys.stderr)
    sys.exit(1)

# Aggregate by category
stats_by_category = defaultdict(lambda: {
    "total": 0,
    "sent": 0,
    "failed": 0,
    "skipped": 0,
})

for d in deliveries:
    category = d.get("category", "unknown")
    status = d.get("delivery_status", "unknown")
    
    stats_by_category[category]["total"] += 1
    
    if status == "sent":
        stats_by_category[category]["sent"] += 1
    elif status == "failed":
        stats_by_category[category]["failed"] += 1
    elif status == "skipped":
        stats_by_category[category]["skipped"] += 1

# Calculate campaign duration and rate
timestamps = [d.get("sent_at") for d in deliveries if d.get("sent_at")]
duration_seconds = 0
avg_rate = 0

if len(timestamps) > 1:
    try:
        first = datetime.fromisoformat(timestamps[0].replace("Z", "+00:00"))
        last = datetime.fromisoformat(timestamps[-1].replace("Z", "+00:00"))
        duration_seconds = int((last - first).total_seconds())
        if duration_seconds > 0:
            total_sent = sum(s["sent"] for s in stats_by_category.values())
            avg_rate = round((total_sent / duration_seconds) * 60, 2)
    except:
        pass

# Get date_key
date_key = datetime.utcnow().strftime("%Y-%m-%d")

# Build campaign records for DB
campaign_records = []
for category, stats in stats_by_category.items():
    campaign_records.append({
        "date_key": date_key,
        "category": category,
        "total_recipients": stats["total"],
        "emails_sent": stats["sent"],
        "emails_failed": stats["failed"],
        "emails_skipped": stats["skipped"],
        "avg_send_rate_per_minute": avg_rate if avg_rate > 0 else None,
        "campaign_duration_seconds": duration_seconds if duration_seconds > 0 else None,
    })

# Generate text report
report_lines = [
    "=" * 60,
    "CAMPAIGN REPORT",
    f"Date: {date_key}",
    f"Run ID: {os.environ['RUN_ID']}",
    "=" * 60,
    "",
]

for category, stats in stats_by_category.items():
    report_lines.extend([
        f"Category: {category}",
        f"  Total Recipients: {stats['total']}",
        f"  ✓ Sent: {stats['sent']}",
        f"  ✗ Failed: {stats['failed']}",
        f"  ⊘ Skipped: {stats['skipped']}",
        "",
    ])

if duration_seconds > 0:
    report_lines.extend([
        f"Campaign Duration: {duration_seconds}s",
        f"Average Send Rate: {avg_rate} emails/min",
        "",
    ])

report_lines.append("=" * 60)

# Write text report
with open(os.environ["OUTPUT_FILE"], "w") as f:
    f.write("\n".join(report_lines))

# Write to database
print(json.dumps(campaign_records))
PYTHON

CAMPAIGN_RECORDS=$(python3 - <<'PYTHON'
import json
import sys
import os
from datetime import datetime
from collections import defaultdict

with open(os.environ["INPUT_FILE"]) as f:
    deliveries = json.load(f)

stats_by_category = defaultdict(lambda: {"total": 0, "sent": 0, "failed": 0, "skipped": 0})

for d in deliveries:
    category = d.get("category", "unknown")
    status = d.get("delivery_status", "unknown")
    stats_by_category[category]["total"] += 1
    if status == "sent": stats_by_category[category]["sent"] += 1
    elif status == "failed": stats_by_category[category]["failed"] += 1
    elif status == "skipped": stats_by_category[category]["skipped"] += 1

timestamps = [d.get("sent_at") for d in deliveries if d.get("sent_at")]
duration_seconds = 0
avg_rate = 0

if len(timestamps) > 1:
    try:
        first = datetime.fromisoformat(timestamps[0].replace("Z", "+00:00"))
        last = datetime.fromisoformat(timestamps[-1].replace("Z", "+00:00"))
        duration_seconds = int((last - first).total_seconds())
        if duration_seconds > 0:
            total_sent = sum(s["sent"] for s in stats_by_category.values())
            avg_rate = round((total_sent / duration_seconds) * 60, 2)
    except:
        pass

date_key = datetime.utcnow().strftime("%Y-%m-%d")

campaign_records = []
for category, stats in stats_by_category.items():
    campaign_records.append({
        "date_key": date_key,
        "category": category,
        "total_recipients": stats["total"],
        "emails_sent": stats["sent"],
        "emails_failed": stats["failed"],
        "emails_skipped": stats["skipped"],
        "avg_send_rate_per_minute": avg_rate if avg_rate > 0 else None,
        "campaign_duration_seconds": duration_seconds if duration_seconds > 0 else None,
    })

print(json.dumps(campaign_records))
PYTHON
)

# Write to database
python3 "${PROJECT_ROOT}/scripts/data_writer.py" write \
  --table result_campaigns \
  --conflict "date_key,category" \
  --run-id "${RUN_ID}" \
  --records "${CAMPAIGN_RECORDS}" >&2

# === Output validation ===
[ -s "${OUTPUT_FILE}" ] || { echo "ERROR: Output empty: ${OUTPUT_FILE}"; exit 1; }

echo "OK: campaign-reporter complete" >&2
cat "${OUTPUT_FILE}"
