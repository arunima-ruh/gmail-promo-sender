---
name: unsubscribe-filter
version: 1.0.0
description: "Filters out unsubscribed emails from the client list before sending"
user-invocable: false
metadata:
  openclaw:
    requires:
      bins: [bash, python3]
      env: [RUN_ID, DATA_INGESTION_BASE_URL, DATA_INGESTION_ORG_ID, DATA_INGESTION_AGENT_ID]
---

# Unsubscribe Filter

## I/O Contract

- **Input:** `/tmp/sheets-reader_${RUN_ID}.json` (JSON array from Google Sheets)
- **Output:** `/tmp/filtered-recipients_${RUN_ID}.json` (JSON array without unsubscribed emails)
- **DB Read:** `result_unsubscribes` (via data_writer.py query)

## Rules

- Read unsubscribe list from database before filtering
- Remove any email that appears in result_unsubscribes table
- Preserve all other fields (name, category) in output
- If no unsubscribes exist, output = input

## Execute

```bash
bash {baseDir}/scripts/run.sh
```
