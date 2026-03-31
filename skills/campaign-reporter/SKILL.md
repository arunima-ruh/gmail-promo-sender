---
name: campaign-reporter
version: 1.0.0
description: "Generates campaign report (sent/failed/skipped stats) and emails to your inbox"
user-invocable: false
metadata:
  openclaw:
    requires:
      bins: [bash, python3]
      env: [RUN_ID, DATA_INGESTION_BASE_URL, DATA_INGESTION_ORG_ID, DATA_INGESTION_AGENT_ID, REPORT_EMAIL]
---

# Campaign Reporter

## I/O Contract

- **Input:** `/tmp/delivery-results_${RUN_ID}.json` (JSON array from email-sender)
- **Output:** `/tmp/campaign-report_${RUN_ID}.txt` (plain text report)
- **DB Write:** `result_campaigns` (via data_writer.py)

## Rules

- Aggregate delivery results by category
- Calculate: total_recipients, emails_sent, emails_failed, emails_skipped
- Compute send rate (emails/minute) and campaign duration
- Write campaign stats to database
- Generate human-readable plain text report
- Report should be ready for email delivery

## Execute

```bash
bash {baseDir}/scripts/run.sh
```
