---
name: data-writer
version: 1.0.0
description: "Write campaign data to the database (deliveries, campaign stats, unsubscribes)"
user-invocable: false
metadata:
  openclaw:
    requires:
      bins: [python3]
      env: [RUN_ID, DATA_INGESTION_BASE_URL, DATA_INGESTION_ORG_ID, DATA_INGESTION_AGENT_ID]
---

# Data Writer

## Purpose

Internal skill for writing campaign data to the database. Called by other skills (email-sender, campaign-reporter) to persist results.

## Safety

- Only allows writes to: result_email_deliveries, result_campaigns, result_unsubscribes
- All operations use upsert (no DELETE/DROP/TRUNCATE)
- Requires run_id for audit trail

## Usage

```bash
python3 {baseDir}/../../scripts/data_writer.py write \
  --table result_email_deliveries \
  --conflict "date_key,recipient_email" \
  --run-id "${RUN_ID}" \
  --records '[{...}]'
```

## Commands

- `write` — Write records to a table (upsert)
- `query` — Query records from a table (read-only)
- `provision` — Provision agent schema (one-time setup)
