#!/usr/bin/env bash
set -euo pipefail

# test-workflow.sh — Manual test of the email campaign workflow

echo "=== Testing Gmail Promo Sender Workflow ===" >&2
echo "" >&2

# === Step 1: Validate environment ===
echo "Step 1: Validating environment..." >&2
bash check-environment.sh || {
  echo "✗ Environment validation failed. Fix issues and retry." >&2
  exit 1
}
echo "" >&2

# === Step 2: Generate test run ID ===
export RUN_ID=$(python3 -c "import uuid; print(uuid.uuid4())")
export DATE_KEY=$(date -u +%Y-%m-%d)

echo "Test Run ID: ${RUN_ID}" >&2
echo "Date Key: ${DATE_KEY}" >&2
echo "" >&2

# === Step 3: Provision schema (idempotent) ===
echo "Step 3: Provisioning schema..." >&2
python3 scripts/data_writer.py provision >/dev/null 2>&1 && echo "  ✓ Schema provisioned" >&2 || {
  echo "  ✗ Schema provisioning failed" >&2
  exit 1
}
echo "" >&2

# === Step 4: Create sample client list ===
echo "Step 4: Creating sample client list..." >&2
cat > /tmp/sheets-reader_${RUN_ID}.json <<'EOF'
[
  {"Name": "Alice Test", "Email": "alice@example.com", "Type": "ecommerce"},
  {"Name": "Bob Test", "Email": "bob@example.com", "Type": "ecommerce"},
  {"Name": "Charlie Test", "Email": "charlie@example.com", "Type": "saas"}
]
EOF
echo "  ✓ Sample client list created: /tmp/sheets-reader_${RUN_ID}.json" >&2
echo "" >&2

# === Step 5: Test unsubscribe filter ===
echo "Step 5: Testing unsubscribe filter..." >&2
bash skills/unsubscribe-filter/scripts/run.sh && echo "  ✓ Filter passed" >&2 || {
  echo "  ✗ Filter failed" >&2
  exit 1
}
echo "" >&2

# === Step 6: Create sample delivery results ===
echo "Step 6: Creating sample delivery results..." >&2
cat > /tmp/delivery-results_${RUN_ID}.json <<EOF
[
  {
    "recipient_email": "alice@example.com",
    "recipient_name": "Alice Test",
    "category": "ecommerce",
    "delivery_status": "sent",
    "sent_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  },
  {
    "recipient_email": "bob@example.com",
    "recipient_name": "Bob Test",
    "category": "ecommerce",
    "delivery_status": "sent",
    "sent_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  },
  {
    "recipient_email": "charlie@example.com",
    "recipient_name": "Charlie Test",
    "category": "saas",
    "delivery_status": "failed",
    "error_message": "SMTP connection timeout"
  }
]
EOF
echo "  ✓ Sample delivery results created: /tmp/delivery-results_${RUN_ID}.json" >&2
echo "" >&2

# === Step 7: Test campaign reporter ===
echo "Step 7: Testing campaign reporter..." >&2
bash skills/campaign-reporter/scripts/run.sh && echo "  ✓ Reporter passed" >&2 || {
  echo "  ✗ Reporter failed" >&2
  exit 1
}
echo "" >&2

# === Step 8: Display report ===
echo "Step 8: Displaying generated report..." >&2
cat /tmp/campaign-report_${RUN_ID}.txt
echo "" >&2

# === Step 9: Query database ===
echo "Step 9: Querying campaign stats from database..." >&2
python3 scripts/data_writer.py query \
  --table result_campaigns \
  --filters "{\"date_key\": \"${DATE_KEY}\"}" \
  --limit 10 | jq .
echo "" >&2

# === Step 10: Cleanup ===
echo "Step 10: Cleaning up test files..." >&2
rm -f /tmp/sheets-reader_${RUN_ID}.json
rm -f /tmp/filtered-recipients_${RUN_ID}.json
rm -f /tmp/delivery-results_${RUN_ID}.json
rm -f /tmp/campaign-report_${RUN_ID}.txt
echo "  ✓ Test files removed" >&2
echo "" >&2

echo "✓ Workflow test completed successfully!" >&2
echo "" >&2
echo "Next steps:" >&2
echo "  1. Set up Google Sheets integration (GOOGLE_SHEET_ID, GOOGLE_SERVICE_ACCOUNT_JSON)" >&2
echo "  2. Configure Gmail SMTP (SMTP_HOST, SMTP_PORT, SMTP_USERNAME, SMTP_PASSWORD)" >&2
echo "  3. Trigger a real campaign via the agent" >&2
