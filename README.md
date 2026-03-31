# Gmail Promo Sender 📨

**On-demand promotional email sender with Google Sheets client list, Gmail SMTP delivery, rate limiting, unsubscribe handling, and email reports.**

---

## Features

- ✅ **Google Sheets Integration** — Read client lists (Name, Email, Type columns) via service account
- ✅ **Unsubscribe Management** — Automatically filters out unsubscribed emails before sending
- ✅ **Gmail SMTP Delivery** — Sends emails via Gmail with ~30 emails/minute rate limiting
- ✅ **Delivery Tracking** — Per-recipient delivery status (sent/failed/skipped) stored in database
- ✅ **Campaign Reports** — Aggregated stats by category with send rate and duration metrics
- ✅ **Email Reports** — Campaign summaries delivered to your inbox

---

## Quick Start

### 1. Clone and Install

```bash
git clone <your-repo-url>
cd gmail-promo-sender
bash install-dependencies.sh
```

### 2. Configure Environment

```bash
cp .env.example .env
# Edit .env with your credentials
```

**Required Environment Variables:**

| Variable | Description |
|----------|-------------|
| `DATA_INGESTION_BASE_URL` | Data ingestion service URL |
| `DATA_INGESTION_ORG_ID` | Your organization ID |
| `DATA_INGESTION_AGENT_ID` | Agent ID (gmail-promo-sender) |
| `GOOGLE_SHEET_ID` | Google Sheet ID containing client list |
| `GOOGLE_SERVICE_ACCOUNT_JSON` | Service account credentials JSON |
| `SMTP_HOST` | SMTP server (smtp.gmail.com) |
| `SMTP_PORT` | SMTP port (587 for TLS) |
| `SMTP_USERNAME` | Your Gmail address |
| `SMTP_PASSWORD` | Gmail app password (not your account password) |
| `REPORT_EMAIL` | Where to send campaign reports |

### 3. Validate Environment

```bash
bash check-environment.sh
```

### 4. Test Workflow (Optional)

```bash
bash test-workflow.sh
```

This creates sample data and tests the full pipeline without sending real emails.

---

## Usage

### Deploy as OpenClaw Agent

1. **Copy to OpenClaw workspace:**
   ```bash
   cp -r gmail-promo-sender /path/to/openclaw/workspace/agents/
   ```

2. **Start OpenClaw:**
   ```bash
   openclaw gateway start
   ```

3. **Trigger a campaign:**
   Send a message to the agent:
   ```
   Run promotional email campaign
   ```

### Manual Workflow

You can also run the workflow manually:

```bash
export RUN_ID=$(python3 -c "import uuid; print(uuid.uuid4())")
export DATE_KEY=$(date -u +%Y-%m-%d)

# Provision schema (first run only)
python3 scripts/data_writer.py provision

# Run workflow steps
# 1. Read Google Sheets (requires external skill: gws-sheets-read)
# 2. Filter unsubscribed emails
bash skills/unsubscribe-filter/scripts/run.sh

# 3. Send emails (requires external skill: gws-gmail-send)
# 4. Generate report
bash skills/campaign-reporter/scripts/run.sh

# Display report
cat /tmp/campaign-report_${RUN_ID}.txt
```

---

## Google Sheets Setup

### Required Columns

Your Google Sheet must have these columns (case-sensitive):

| Column | Description |
|--------|-------------|
| `Name` | Client name (optional but recommended) |
| `Email` | Client email address (required) |
| `Type` | Category/type (e.g., "ecommerce", "saas") |

### Service Account Setup

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a service account
3. Enable Google Sheets API
4. Share your Google Sheet with the service account email
5. Download the JSON key file
6. Set `GOOGLE_SERVICE_ACCOUNT_JSON` to the JSON content

---

## Gmail SMTP Setup

### Enable App Passwords

1. Go to [Google Account Security](https://myaccount.google.com/security)
2. Enable **2-Step Verification**
3. Go to **App Passwords**
4. Generate a new app password for "Mail"
5. Use this password in `SMTP_PASSWORD` (not your account password)

### Rate Limiting

Gmail SMTP has a limit of ~30 emails per minute. The agent respects this limit automatically.

---

## Unsubscribe Management

### Add an Email to Unsubscribe List

Ask the agent:
```
Add user@example.com to unsubscribe list
```

The agent will add the email to `result_unsubscribes` table and exclude it from future campaigns.

### Query Unsubscribe List

```bash
python3 scripts/data_writer.py query \
  --table result_unsubscribes \
  --limit 1000
```

---

## Database Schema

### result_email_deliveries

Per-recipient delivery tracking.

| Column | Type | Description |
|--------|------|-------------|
| date_key | string | Campaign date (YYYY-MM-DD) |
| recipient_email | string | Client email |
| recipient_name | string | Client name |
| category | string | Client category |
| delivery_status | string | sent, failed, bounced, skipped |
| sent_at | datetime | Sent timestamp |
| error_message | text | Error details |

### result_campaigns

Campaign-level statistics.

| Column | Type | Description |
|--------|------|-------------|
| date_key | string | Campaign date |
| category | string | Category |
| total_recipients | integer | Total recipients |
| emails_sent | integer | Successfully sent |
| emails_failed | integer | Failed to send |
| emails_skipped | integer | Unsubscribed |
| avg_send_rate_per_minute | float | Send rate |
| campaign_duration_seconds | integer | Duration |

### result_unsubscribes

Unsubscribe list.

| Column | Type | Description |
|--------|------|-------------|
| email_address | string | Unsubscribed email |
| unsubscribed_at | datetime | Unsubscribe timestamp |
| category | string | Category when unsubscribed |
| reason | text | Unsubscribe reason |

---

## Query Campaign Data

### Today's Campaign Stats

```bash
python3 scripts/data_writer.py query \
  --table result_campaigns \
  --filters '{"date_key": "'$(date -u +%Y-%m-%d)'"}' \
  --limit 10
```

### Failed Deliveries

```bash
python3 scripts/data_writer.py query \
  --table result_email_deliveries \
  --filters '{"delivery_status": "failed"}' \
  --limit 100
```

---

## Troubleshooting

### Environment Validation Failed

Run `bash check-environment.sh` to see which variables are missing.

### Data Ingestion Service Unreachable

Check if the service is running:
```bash
curl ${DATA_INGESTION_BASE_URL}/health
```

If on Render free tier, it may need 30-60s to wake from cold start.

### Gmail SMTP Authentication Failed

- Make sure you're using an **App Password**, not your account password
- Enable 2-Step Verification in Google Account settings
- Check SMTP_HOST=smtp.gmail.com and SMTP_PORT=587

### Google Sheets Access Denied

- Make sure the service account email has access to the sheet
- Share the sheet with the service account email (Editor or Viewer role)

---

## Architecture

```
┌──────────────────┐
│  Google Sheets   │
│  (Client List)   │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ sheets-reader    │ (External skill)
│ Reads: Name,     │
│        Email,    │
│        Type      │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ unsubscribe      │
│ -filter          │ Filters out unsubscribed emails
│ Reads: result_   │
│ unsubscribes     │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ email-sender     │ (External skill)
│ Sends via Gmail  │ Rate limit: ~30/min
│ SMTP (~30/min)   │
│ Writes: result_  │
│ email_deliveries │
└────────┬─────────┘
         │
         ▼
┌──────────────────┐
│ campaign         │
│ -reporter        │ Aggregates stats
│ Writes: result_  │ Emails report
│ campaigns        │
└──────────────────┘
```

---

## License

MIT

---

## Support

For issues or questions, open an issue in the repository.
