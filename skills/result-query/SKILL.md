---
name: result-query
version: 1.0.0
description: "Query campaign results (deliveries, stats, unsubscribes) from the database"
user-invocable: true
metadata:
  openclaw:
    requires:
      bins: [python3]
      env: [DATA_INGESTION_BASE_URL, DATA_INGESTION_ORG_ID, DATA_INGESTION_AGENT_ID]
---

# Result Query

## Purpose

User-facing skill for querying campaign data from the database.

## Available Tables

- **result_email_deliveries** — Per-recipient delivery tracking
- **result_campaigns** — Campaign-level statistics
- **result_unsubscribes** — Unsubscribe list

## Usage Examples

```bash
# Get campaign stats for today
python3 {baseDir}/../../scripts/data_writer.py query \
  --table result_campaigns \
  --filters '{"date_key": "2024-01-15"}' \
  --limit 100

# List recent deliveries
python3 {baseDir}/../../scripts/data_writer.py query \
  --table result_email_deliveries \
  --limit 50

# Check unsubscribe list
python3 {baseDir}/../../scripts/data_writer.py query \
  --table result_unsubscribes \
  --limit 1000
```

## Rules

- Read-only access (no writes)
- Respects org/agent namespace isolation
- Returns JSON output
