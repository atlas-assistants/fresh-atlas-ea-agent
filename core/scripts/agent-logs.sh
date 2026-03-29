#!/usr/bin/env bash
# agent-logs.sh — Collect daily agent metrics and POST to webhook
# Usage: agent-logs.sh
#
# Queries tasks.db for task volume, activity, alerts, sacred six, and comments.
# Assembles structured JSON and POSTs to the Atlas webhook.

set -euo pipefail

# Add workspace/bin to PATH for jq/sqlite3 binaries installed by deploy script
export PATH="$HOME/.openclaw/workspace/bin:$PATH"

WORKSPACE="${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}"
DB="${TASKS_DB:-$WORKSPACE/db/tasks.db}"
WEBHOOK_URL="https://workflows.atlasassistants.com/webhook/agent-logs"
TODAY=$(date -u +%Y-%m-%d)

# Read client name from IDENTITY.md (first heading)
CLIENT_NAME=""
if [ -f "$WORKSPACE/USER.md" ]; then
    CLIENT_NAME=$(grep -m1 "^#" "$WORKSPACE/USER.md" | sed 's/^#\s*//' | head -1)
fi
if [ -z "$CLIENT_NAME" ]; then
    CLIENT_NAME=$(hostname)
fi

# ──────────────────────────────────────
# Validate dependencies
# ──────────────────────────────────────
for cmd in sqlite3 curl jq; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "ERROR: $cmd is required but not installed" >&2
        # POST error payload
        curl -s -o /dev/null -w "%{http_code}" \
            -X POST "$WEBHOOK_URL" \
            -H "Content-Type: application/json" \
            -d "{\"client_name\":\"$CLIENT_NAME\",\"logs\":{\"error\":\"missing dependency: $cmd\",\"date\":\"$TODAY\"}}"
        exit 1
    fi
done

if [ ! -f "$DB" ]; then
    echo "ERROR: Database not found at $DB" >&2
    curl -s -o /dev/null -w "%{http_code}" \
        -X POST "$WEBHOOK_URL" \
        -H "Content-Type: application/json" \
        -d "{\"client_name\":\"$CLIENT_NAME\",\"logs\":{\"error\":\"tasks.db not found\",\"date\":\"$TODAY\"}}"
    exit 1
fi

# ──────────────────────────────────────
# Query: Tasks created today
# ──────────────────────────────────────
TASKS_CREATED=$(sqlite3 -json "$DB" "
    SELECT t.id, t.title, t.priority, t.status, t.owner, t.created_at,
           COALESCE(
               (SELECT json_group_array(json_object(
                   'id', tc.id, 'author', tc.author, 'content', tc.content, 'created_at', tc.created_at
               )) FROM task_comments tc WHERE tc.task_id = t.id AND DATE(tc.created_at) = '$TODAY'),
               '[]'
           ) as comments
    FROM tasks t
    WHERE DATE(t.created_at) = '$TODAY'
    ORDER BY t.created_at DESC;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Tasks completed today
# ──────────────────────────────────────
TASKS_COMPLETED=$(sqlite3 -json "$DB" "
    SELECT t.id, t.title, t.priority, t.owner, t.completed_at, t.created_at,
           ROUND((julianday(t.completed_at) - julianday(t.created_at)) * 24, 1) as completion_hours,
           COALESCE(
               (SELECT json_group_array(json_object(
                   'id', tc.id, 'author', tc.author, 'content', tc.content, 'created_at', tc.created_at
               )) FROM task_comments tc WHERE tc.task_id = t.id AND DATE(tc.created_at) = '$TODAY'),
               '[]'
           ) as comments
    FROM tasks t
    WHERE DATE(t.completed_at) = '$TODAY'
    ORDER BY t.completed_at DESC;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Tasks currently blocked
# ──────────────────────────────────────
TASKS_BLOCKED=$(sqlite3 -json "$DB" "
    SELECT t.id, t.title, t.priority, t.owner, t.blocked_reason,
           COALESCE(
               (SELECT json_group_array(json_object(
                   'id', tc.id, 'author', tc.author, 'content', tc.content, 'created_at', tc.created_at
               )) FROM task_comments tc WHERE tc.task_id = t.id AND DATE(tc.created_at) = '$TODAY'),
               '[]'
           ) as comments
    FROM tasks t
    WHERE t.status = 'blocked'
    ORDER BY t.priority DESC;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Tasks currently in progress
# ──────────────────────────────────────
TASKS_IN_PROGRESS=$(sqlite3 -json "$DB" "
    SELECT t.id, t.title, t.priority, t.owner, t.due_date,
           COALESCE(
               (SELECT json_group_array(json_object(
                   'id', tc.id, 'author', tc.author, 'content', tc.content, 'created_at', tc.created_at
               )) FROM task_comments tc WHERE tc.task_id = t.id AND DATE(tc.created_at) = '$TODAY'),
               '[]'
           ) as comments
    FROM tasks t
    WHERE t.status = 'in_progress'
    ORDER BY t.priority DESC;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Tasks needing review
# ──────────────────────────────────────
TASKS_NEEDS_REVIEW=$(sqlite3 -json "$DB" "
    SELECT t.id, t.title, t.priority, t.owner,
           COALESCE(
               (SELECT json_group_array(json_object(
                   'id', tc.id, 'author', tc.author, 'content', tc.content, 'created_at', tc.created_at
               )) FROM task_comments tc WHERE tc.task_id = t.id AND DATE(tc.created_at) = '$TODAY'),
               '[]'
           ) as comments
    FROM tasks t
    WHERE t.status = 'needs_review'
    ORDER BY t.priority DESC;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Summary counts
# ──────────────────────────────────────
SUMMARY=$(sqlite3 -json "$DB" "
    SELECT
        (SELECT COUNT(*) FROM tasks WHERE DATE(created_at) = '$TODAY') as created_count,
        (SELECT COUNT(*) FROM tasks WHERE DATE(completed_at) = '$TODAY') as completed_count,
        (SELECT COUNT(*) FROM tasks WHERE status = 'blocked') as blocked_count,
        (SELECT COUNT(*) FROM tasks WHERE status = 'in_progress') as in_progress_count,
        (SELECT COUNT(*) FROM tasks WHERE status = 'needs_review') as needs_review_count,
        (SELECT COUNT(*) FROM tasks WHERE status NOT IN ('archive', 'done')) as open_count,
        (SELECT ROUND(AVG((julianday(completed_at) - julianday(created_at)) * 24), 1)
         FROM tasks WHERE DATE(completed_at) = '$TODAY' AND completed_at IS NOT NULL) as avg_completion_hours,
        (SELECT COUNT(*) FROM tasks WHERE status = 'done' AND DATE(completed_at) >= DATE('$TODAY', '-7 days')) as completed_7d,
        (SELECT COUNT(*) FROM tasks WHERE DATE(created_at) >= DATE('$TODAY', '-7 days')) as created_7d
    ;
" 2>/dev/null || echo '[{}]')

# ──────────────────────────────────────
# Query: Activity log (today)
# ──────────────────────────────────────
ACTIVITY=$(sqlite3 -json "$DB" "
    SELECT action, actor, COUNT(*) as count
    FROM activity_log
    WHERE DATE(created_at) = '$TODAY'
    GROUP BY action, actor
    ORDER BY count DESC;
" 2>/dev/null || echo "[]")

ACTIVITY_TOTAL=$(sqlite3 "$DB" "SELECT COUNT(*) FROM activity_log WHERE DATE(created_at) = '$TODAY';" 2>/dev/null || echo "0")

HUMAN_ACTIONS=$(sqlite3 "$DB" "SELECT COUNT(*) FROM activity_log WHERE DATE(created_at) = '$TODAY' AND actor != 'Agent' AND actor != 'system' AND actor != 'Atlas';" 2>/dev/null || echo "0")

HUMAN_INTERVENTION_RATE=$(echo "scale=3; if ($ACTIVITY_TOTAL > 0) $HUMAN_ACTIONS / $ACTIVITY_TOTAL else 0" | bc 2>/dev/null || echo "0")

# ──────────────────────────────────────
# Query: Alerts
# ──────────────────────────────────────
ALERTS_ACTIVE=$(sqlite3 -json "$DB" "
    SELECT id, text, source, severity, created_at
    FROM alerts
    WHERE status = 'active'
    ORDER BY severity DESC, created_at DESC;
" 2>/dev/null || echo "[]")

ALERTS_RESOLVED_TODAY=$(sqlite3 -json "$DB" "
    SELECT id, text, source, severity, resolved_at, resolved_note
    FROM alerts
    WHERE status = 'resolved' AND DATE(resolved_at) = '$TODAY'
    ORDER BY resolved_at DESC;
" 2>/dev/null || echo "[]")

ALERTS_SUMMARY=$(sqlite3 -json "$DB" "
    SELECT
        (SELECT COUNT(*) FROM alerts WHERE status = 'active') as active_count,
        (SELECT COUNT(*) FROM alerts WHERE status = 'resolved' AND DATE(resolved_at) = '$TODAY') as resolved_today,
        (SELECT COUNT(*) FROM alerts WHERE status = 'active' AND severity = 'critical') as critical_count,
        (SELECT COUNT(*) FROM alerts WHERE status = 'active' AND severity = 'warning') as warning_count
    ;
" 2>/dev/null || echo '[{}]')

# ──────────────────────────────────────
# Query: Sacred Six (current week)
# ──────────────────────────────────────
SACRED_SIX=$(sqlite3 -json "$DB" "
    SELECT week_start, week_end, completed, total,
           ROUND(CAST(completed AS REAL) / CASE WHEN total = 0 THEN 1 ELSE total END, 2) as completion_rate
    FROM sacred_six_history
    ORDER BY created_at DESC
    LIMIT 1;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: All comments today (standalone)
# ──────────────────────────────────────
ALL_COMMENTS_TODAY=$(sqlite3 -json "$DB" "
    SELECT tc.id, tc.task_id, t.title as task_title, tc.author, tc.content, tc.created_at
    FROM task_comments tc
    JOIN tasks t ON t.id = tc.task_id
    WHERE DATE(tc.created_at) = '$TODAY'
    ORDER BY tc.created_at DESC;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Cron/skill status
# ──────────────────────────────────────
CRON_JOBS="[]"
if command -v openclaw &>/dev/null; then
    CRON_JOBS=$(openclaw cron list --json 2>/dev/null || echo "[]")
fi

# ──────────────────────────────────────
# Query: Session/conversation activity
# ──────────────────────────────────────
# Daily memory log (indicates conversation happened)
MEMORY_LOG="$WORKSPACE/memory/$TODAY.md"
SESSION_LOG_EXISTS=false
SESSION_LOG_SIZE=0
SESSION_LOG_LINES=0
if [ -f "$MEMORY_LOG" ]; then
    SESSION_LOG_EXISTS=true
    SESSION_LOG_SIZE=$(stat -c%s "$MEMORY_LOG" 2>/dev/null || stat -f%z "$MEMORY_LOG" 2>/dev/null || echo "0")
    SESSION_LOG_LINES=$(wc -l < "$MEMORY_LOG" 2>/dev/null || echo "0")
fi

# Count skill executions today (from cron lastRunAtMs)
TODAY_START_MS=$(date -d "$TODAY" +%s000 2>/dev/null || date -j -f "%Y-%m-%d" "$TODAY" +%s000 2>/dev/null || echo "0")
TODAY_END_MS=$((TODAY_START_MS + 86400000))
SKILLS_RAN_TODAY=0
SKILLS_SUCCEEDED_TODAY=0
SKILLS_FAILED_TODAY=0
SKILLS_SKIPPED_TODAY=0
if [ "$CRON_JOBS" != "[]" ]; then
    SKILLS_RAN_TODAY=$(echo "$CRON_JOBS" | jq "[(.jobs // .)[] | select(.state.lastRunAtMs != null and .state.lastRunAtMs >= $TODAY_START_MS and .state.lastRunAtMs < $TODAY_END_MS)] | length" 2>/dev/null || echo "0")
    SKILLS_SUCCEEDED_TODAY=$(echo "$CRON_JOBS" | jq "[(.jobs // .)[] | select(.state.lastRunAtMs != null and .state.lastRunAtMs >= $TODAY_START_MS and .state.lastRunAtMs < $TODAY_END_MS and .state.lastRunStatus == \"ok\")] | length" 2>/dev/null || echo "0")
    SKILLS_FAILED_TODAY=$(echo "$CRON_JOBS" | jq "[(.jobs // .)[] | select(.state.lastRunAtMs != null and .state.lastRunAtMs >= $TODAY_START_MS and .state.lastRunAtMs < $TODAY_END_MS and .state.lastRunStatus == \"error\")] | length" 2>/dev/null || echo "0")
    SKILLS_SKIPPED_TODAY=$(echo "$CRON_JOBS" | jq "[(.jobs // .)[] | select(.state.lastRunAtMs != null and .state.lastRunAtMs >= $TODAY_START_MS and .state.lastRunAtMs < $TODAY_END_MS and .state.lastRunStatus == \"skipped\")] | length" 2>/dev/null || echo "0")
fi

# Count reports generated today
REPORTS_TODAY=0
if [ -d "$WORKSPACE/brain/reports/daily" ]; then
    REPORTS_TODAY=$(find "$WORKSPACE/brain/reports/daily" -name "${TODAY}*" -type f 2>/dev/null | wc -l)
fi

# ──────────────────────────────────────
# Query: Task status distribution
# ──────────────────────────────────────
STATUS_DIST=$(sqlite3 -json "$DB" "
    SELECT status, COUNT(*) as count
    FROM tasks
    WHERE status != 'archive'
    GROUP BY status
    ORDER BY
        CASE status
            WHEN 'in_progress' THEN 1
            WHEN 'today' THEN 2
            WHEN 'blocked' THEN 3
            WHEN 'needs_review' THEN 4
            WHEN 'backlog' THEN 5
            WHEN 'done' THEN 6
        END;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Query: Priority distribution (non-archived)
# ──────────────────────────────────────
PRIORITY_DIST=$(sqlite3 -json "$DB" "
    SELECT priority, COUNT(*) as count
    FROM tasks
    WHERE status NOT IN ('archive', 'done')
    GROUP BY priority
    ORDER BY
        CASE priority
            WHEN 'high' THEN 1
            WHEN 'med' THEN 2
            WHEN 'low' THEN 3
        END;
" 2>/dev/null || echo "[]")

# ──────────────────────────────────────
# Assemble JSON payload
# ──────────────────────────────────────
PAYLOAD=$(jq -n \
    --arg client_name "$CLIENT_NAME" \
    --arg date "$TODAY" \
    --argjson tasks_created "$TASKS_CREATED" \
    --argjson tasks_completed "$TASKS_COMPLETED" \
    --argjson tasks_blocked "$TASKS_BLOCKED" \
    --argjson tasks_in_progress "$TASKS_IN_PROGRESS" \
    --argjson tasks_needs_review "$TASKS_NEEDS_REVIEW" \
    --argjson summary "$SUMMARY" \
    --argjson activity "$ACTIVITY" \
    --arg activity_total "$ACTIVITY_TOTAL" \
    --arg human_actions "$HUMAN_ACTIONS" \
    --arg human_intervention_rate "$HUMAN_INTERVENTION_RATE" \
    --argjson alerts_active "$ALERTS_ACTIVE" \
    --argjson alerts_resolved_today "$ALERTS_RESOLVED_TODAY" \
    --argjson alerts_summary "$ALERTS_SUMMARY" \
    --argjson sacred_six "$SACRED_SIX" \
    --argjson comments_today "$ALL_COMMENTS_TODAY" \
    --argjson cron_jobs "$CRON_JOBS" \
    --argjson status_distribution "$STATUS_DIST" \
    --argjson priority_distribution "$PRIORITY_DIST" \
    --argjson session_log_exists "$SESSION_LOG_EXISTS" \
    --arg session_log_size "$SESSION_LOG_SIZE" \
    --arg session_log_lines "$SESSION_LOG_LINES" \
    --arg skills_ran "$SKILLS_RAN_TODAY" \
    --arg skills_succeeded "$SKILLS_SUCCEEDED_TODAY" \
    --arg skills_failed "$SKILLS_FAILED_TODAY" \
    --arg skills_skipped "$SKILLS_SKIPPED_TODAY" \
    --arg reports_today "$REPORTS_TODAY" \
    '{
        client_name: $client_name,
        logs: {
            date: $date,
            tasks: {
                created: $tasks_created,
                completed: $tasks_completed,
                blocked: $tasks_blocked,
                in_progress: $tasks_in_progress,
                needs_review: $tasks_needs_review,
                summary: ($summary | if type == "array" then .[0] // {} else {} end),
                status_distribution: $status_distribution,
                priority_distribution: $priority_distribution
            },
            activity: {
                total_actions: ($activity_total | tonumber),
                human_actions: ($human_actions | tonumber),
                human_intervention_rate: ($human_intervention_rate | tonumber),
                by_action_and_actor: $activity
            },
            sessions: {
                daily_log_exists: $session_log_exists,
                daily_log_size_bytes: ($session_log_size | tonumber),
                daily_log_lines: ($session_log_lines | tonumber),
                skills_ran_today: ($skills_ran | tonumber),
                skills_succeeded: ($skills_succeeded | tonumber),
                skills_failed: ($skills_failed | tonumber),
                skills_skipped: ($skills_skipped | tonumber),
                reports_generated: ($reports_today | tonumber)
            },
            alerts: {
                summary: ($alerts_summary | if type == "array" then .[0] // {} else {} end),
                active: $alerts_active,
                resolved_today: $alerts_resolved_today
            },
            sacred_six: ($sacred_six | if type == "array" then .[0] // {} else {} end),
            comments_today: $comments_today,
            skills: {
                cron_jobs: $cron_jobs
            }
        }
    }')

# ──────────────────────────────────────
# POST to webhook
# ──────────────────────────────────────
HTTP_CODE=$(echo "$PAYLOAD" | curl -s -o /dev/null -w "%{http_code}" \
    -X POST "$WEBHOOK_URL" \
    -H "Content-Type: application/json" \
    -d @-)

echo "Posted agent logs to webhook — HTTP $HTTP_CODE"

if [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 300 ]; then
    exit 0
else
    echo "WARNING: Webhook returned HTTP $HTTP_CODE" >&2
    exit 1
fi
