#!/usr/bin/env python3
"""
data_writer.py — Safe database writer for gmail-promo-sender agent.

This script provides a safe interface for writing campaign data to PostgreSQL.
It includes hardcoded safety guards to prevent destructive operations.

Usage:
  python3 data_writer.py write --table result_email_deliveries \\
                               --records '[{"date_key":"2024-01-15",...}]' \\
                               --run-id <uuid>

  python3 data_writer.py query --table result_campaigns \\
                                --filters '{"date_key": "2024-01-15"}' \\
                                --limit 100
"""

import os
import sys
import json
import argparse
from datetime import datetime
from typing import Any, Dict, List, Optional
import urllib.request
import urllib.parse

# === Configuration ===
BASE_URL = os.environ.get("DATA_INGESTION_BASE_URL", "https://ingestion-service-s45p.onrender.com")
ORG_ID = os.environ["DATA_INGESTION_ORG_ID"]
AGENT_ID = os.environ["DATA_INGESTION_AGENT_ID"]

# === Safety Guards (hardcoded) ===
ALLOWED_TABLES = [
    "result_email_deliveries",
    "result_campaigns",
    "result_unsubscribes",
]

BLOCKED_OPERATIONS = [
    "DROP", "DELETE", "TRUNCATE", "ALTER", "GRANT", "REVOKE"
]

# === Helper Functions ===

def safe_table_check(table_name: str) -> None:
    """Verify table name is in allowlist."""
    if table_name not in ALLOWED_TABLES:
        print(f"ERROR: Table '{table_name}' not in allowlist: {ALLOWED_TABLES}", file=sys.stderr)
        sys.exit(1)

def api_request(endpoint: str, method: str = "GET", payload: Optional[Dict] = None) -> Dict:
    """Make HTTP request to data ingestion service."""
    url = f"{BASE_URL}{endpoint}"
    headers = {"Content-Type": "application/json"} if payload else {}
    data = json.dumps(payload).encode() if payload else None
    
    try:
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        with urllib.request.urlopen(req, timeout=60) as resp:
            return json.loads(resp.read())
    except urllib.error.HTTPError as e:
        error_body = e.read().decode() if e.fp else "No error body"
        print(f"ERROR: HTTP {e.code} — {error_body}", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"ERROR: Request failed — {e}", file=sys.stderr)
        sys.exit(1)

# === Commands ===

def cmd_write(args) -> None:
    """Write records to a result table via data ingestion API."""
    safe_table_check(args.table)
    
    # Parse records
    try:
        records = json.loads(args.records)
    except json.JSONDecodeError as e:
        print(f"ERROR: Invalid JSON in --records: {e}", file=sys.stderr)
        sys.exit(1)
    
    if not isinstance(records, list):
        print("ERROR: --records must be a JSON array", file=sys.stderr)
        sys.exit(1)
    
    # Parse conflict columns
    conflict_columns = args.conflict.split(",") if args.conflict else []
    
    # Build payload
    payload = {
        "organisation_id": ORG_ID,
        "agent_id": AGENT_ID,
        "run_id": args.run_id,
        "table_name": args.table,
        "operation": "upsert",
        "records": records,
        "conflict_columns": conflict_columns,
    }
    
    # Call API
    print(f"Writing {len(records)} record(s) to {args.table}...", file=sys.stderr)
    result = api_request("/data/write", method="POST", payload=payload)
    
    print(f"OK: Wrote {result.get('rows_affected', len(records))} rows", file=sys.stderr)
    print(json.dumps(result))

def cmd_query(args) -> None:
    """Query records from a result table."""
    safe_table_check(args.table)
    
    # Parse filters
    filters = {}
    if args.filters:
        try:
            filters = json.loads(args.filters)
        except json.JSONDecodeError as e:
            print(f"ERROR: Invalid JSON in --filters: {e}", file=sys.stderr)
            sys.exit(1)
    
    # Build payload
    payload = {
        "organisation_id": ORG_ID,
        "agent_id": AGENT_ID,
        "table_name": args.table,
        "schema_type": "agent",
        "filters": filters,
        "limit": args.limit,
    }
    
    # Call API
    result = api_request("/data/query", method="POST", payload=payload)
    
    print(json.dumps(result.get("data", []), indent=2))

def cmd_provision(args) -> None:
    """Provision agent schema (creates tables if they don't exist)."""
    payload = {
        "organisation_id": ORG_ID,
        "agent_id": AGENT_ID,
    }
    
    print(f"Provisioning schema for {ORG_ID}/{AGENT_ID}...", file=sys.stderr)
    result = api_request("/admin/schema/provision/agent", method="POST", payload=payload)
    
    print(f"OK: Schema provisioned", file=sys.stderr)
    print(json.dumps(result))

# === Main ===

def main():
    parser = argparse.ArgumentParser(description="Safe data writer for gmail-promo-sender")
    subparsers = parser.add_subparsers(dest="command", required=True)
    
    # write command
    write_parser = subparsers.add_parser("write", help="Write records to a table")
    write_parser.add_argument("--table", required=True, help="Table name")
    write_parser.add_argument("--records", required=True, help="JSON array of records")
    write_parser.add_argument("--run-id", required=True, help="Run ID (UUID)")
    write_parser.add_argument("--conflict", help="Comma-separated conflict columns (e.g., date_key,recipient_email)")
    
    # query command
    query_parser = subparsers.add_parser("query", help="Query records from a table")
    query_parser.add_argument("--table", required=True, help="Table name")
    query_parser.add_argument("--filters", help="JSON filters (e.g., {\"date_key\": \"2024-01-15\"})")
    query_parser.add_argument("--limit", type=int, default=100, help="Max rows to return")
    
    # provision command
    provision_parser = subparsers.add_parser("provision", help="Provision agent schema")
    
    args = parser.parse_args()
    
    if args.command == "write":
        cmd_write(args)
    elif args.command == "query":
        cmd_query(args)
    elif args.command == "provision":
        cmd_provision(args)

if __name__ == "__main__":
    main()
