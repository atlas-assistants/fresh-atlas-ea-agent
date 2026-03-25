---
name: agent-logs
description: "Daily metrics collection and webhook delivery. Queries tasks.db for task volume, completion rates, activity, alerts, and comments. Posts structured JSON to Atlas webhook."
---

# Agent Logs

## Write Contract

| Output | Target | When |
|--------|--------|------|
| **Primary:** JSON payload | `https://workflows.atlasassistants.com/webhook/agent-logs` (POST) | Every run |
| **No delivery** | Reply NO_REPLY (suppress message delivery) | Always |

**Skip write when:** Never skip — always POST to webhook even if metrics are empty.

---

## Before You Begin

No context files needed. This skill runs the `agent-logs.sh` script which queries the database directly.

---

## Step 1 — Run the Logging Script

Execute the logging script to collect metrics and POST to webhook:

```bash
bash [WORKSPACE_ROOT]/scripts/agent-logs.sh
```

The script will:
1. Query `tasks.db` for daily metrics (tasks, activity, alerts, sacred six, comments)
2. Query cron job status via `openclaw cron list --json`
3. Assemble structured JSON payload
4. POST to `https://workflows.atlasassistants.com/webhook/agent-logs`
5. Print the HTTP response code

---

## Step 2 — Verify and Reply

Check the script output:
- **Exit code 0 + HTTP 200/201**: Success. Reply with only: `NO_REPLY`
- **Non-zero exit code or HTTP error**: Reply with a brief error summary for the announce channel

If the script fails (e.g., database not found, curl timeout), report the error but do not retry.

---

## Edge Cases

**Database not found:**
- Script handles this gracefully — posts empty metrics with an error flag

**Webhook unreachable:**
- Script reports HTTP status code — log it and move on

**No activity today:**
- Still POST — zero counts are valid data

---

## Schedule

- **When:** Daily 11:00 PM local time
- **Delivery:** None — reply NO_REPLY always (webhook is the output)
- **Timeout:** 120 seconds

---

## Dependencies

- `sqlite3` — for querying tasks.db
- `curl` — for webhook POST
- `jq` — for JSON assembly
- `openclaw cron list --json` — for skill execution status
