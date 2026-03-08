#!/usr/bin/env bash
# generate-config.sh — Replace [PLACEHOLDER] tokens in workspace files with real values
# Called by the agent during onboarding after collecting intake data
#
# Usage: generate-config.sh <intake-values.json> [workspace-path]
#
# intake-values.json format:
# {
#   "EXECUTIVE_NAME": "John Smith",
#   "EXECUTIVE_FIRST_NAME": "John",
#   "COMPANY_NAME": "Atlas Assistants",
#   ...
# }

set -euo pipefail

INTAKE_FILE="${1:?Usage: generate-config.sh <intake-values.json> [workspace-path]}"
WORKSPACE="${2:-${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}}"

if [ ! -f "$INTAKE_FILE" ]; then
    echo "ERROR: Intake file not found: $INTAKE_FILE"
    exit 1
fi

if ! command -v jq &>/dev/null; then
    echo "ERROR: jq is required but not installed"
    exit 1
fi

echo "═══════════════════════════════════════════"
echo "  Atlas EA Agent — Config Generation"
echo "═══════════════════════════════════════════"
echo ""
echo "Intake: $INTAKE_FILE"
echo "Target: $WORKSPACE"
echo ""

# ──────────────────────────────────────
# Phase 1: Token Replacement
# ──────────────────────────────────────
# Permission tiers (T1/T2/T3) are embedded directly in AGENTS-template.md.
# The User Directory table uses [EXECUTIVE_PERMISSION_TIER], [EA_PERMISSION_TIER] tokens
# which get replaced below alongside all other intake tokens. No assembly needed.
echo "▸ Phase 1: Replacing tokens in workspace files..."

REPLACED=0
SKIPPED=0

# Read all key-value pairs from intake JSON
while IFS='=' read -r key value; do
    # Skip empty values
    [ -z "$value" ] && continue
    
    # Escape special characters for sed
    escaped_value=$(printf '%s\n' "$value" | sed 's/[&/\]/\\&/g')
    token="\\[$key\\]"
    
    # Replace in all .md files in workspace (not in skills — those have their own tokens)
    found=$(grep -rl "\[$key\]" "$WORKSPACE"/*.md "$WORKSPACE"/second-brain/*.md 2>/dev/null || true)
    
    if [ -n "$found" ]; then
        echo "$found" | while read -r file; do
            sed -i "s/$token/$escaped_value/g" "$file"
        done
        REPLACED=$((REPLACED + 1))
        echo "  ✓ [$key] → $value"
    else
        SKIPPED=$((SKIPPED + 1))
    fi
done < <(jq -r 'to_entries[] | select(.value != null and .value != "") | "\(.key)=\(.value)"' "$INTAKE_FILE")

echo ""
echo "  Replaced: $REPLACED tokens"
echo "  Skipped (no matches): $SKIPPED"

# ──────────────────────────────────────
# Phase 2: Cron Job Generation
# ──────────────────────────────────────
echo ""
echo "▸ Phase 2: Generating cron job configurations..."

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"
MANIFEST="$PACKAGE_DIR/core/cron/cron-manifest.json"

if [ ! -f "$MANIFEST" ]; then
    echo "  ⚠ Cron manifest not found, skipping cron setup"
else
    # Read timezone offset for schedule adjustment
    TZ_OFFSET=$(jq -r '.EXECUTIVE_TIMEZONE_OFFSET // -7' "$INTAKE_FILE")
    GROUP_DM_CH=$(jq -r '.GROUP_DM_CHANNEL_ID // ""' "$INTAKE_FILE")
    PRIMARY_CHANNEL=$(jq -r '.PRIMARY_CHANNEL // "slack"' "$INTAKE_FILE")
    EXECUTIVE_CONTACT=$(jq -r '.EXECUTIVE_CONTACT // ""' "$INTAKE_FILE")
    
    # Compute session key based on channel adapter
    case "$PRIMARY_CHANNEL" in
        slack)      GROUP_DM_SESSION_KEY="agent:main:slack:group:$(echo "$GROUP_DM_CH" | tr '[:upper:]' '[:lower:]')" ;;
        telegram)   GROUP_DM_SESSION_KEY="agent:main:telegram:group:$(echo "$GROUP_DM_CH" | tr '[:upper:]' '[:lower:]')" ;;
        whatsapp)   GROUP_DM_SESSION_KEY="agent:main:whatsapp:group:$(echo "$GROUP_DM_CH" | tr '[:upper:]' '[:lower:]')" ;;
        discord)    GROUP_DM_SESSION_KEY="agent:main:discord:channel:$(echo "$GROUP_DM_CH" | tr '[:upper:]' '[:lower:]')" ;;
        *)          GROUP_DM_SESSION_KEY="agent:main:${PRIMARY_CHANNEL}:group:$(echo "$GROUP_DM_CH" | tr '[:upper:]' '[:lower:]')" ;;
    esac
    
    # Read schedule overrides
    SOD_HOUR=$(jq -r '.SOD_HOUR_UTC // 14' "$INTAKE_FILE")
    EOD_HOUR=$(jq -r '.EOD_HOUR_UTC // 23' "$INTAKE_FILE")
    TRIAGE_AM=$(jq -r '.TRIAGE_AM_HOUR_UTC // 13' "$INTAKE_FILE")
    TRIAGE_PM=$(jq -r '.TRIAGE_PM_HOUR_UTC // 22' "$INTAKE_FILE")
    PREP_HOUR=$(jq -r '.MEETING_PREP_HOUR_UTC // 22' "$INTAKE_FILE")
    
    # Read skill activation flags
    SKILL_SOD=$(jq -r '.SKILL_SOD // true' "$INTAKE_FILE")
    SKILL_EOD=$(jq -r '.SKILL_EOD // true' "$INTAKE_FILE")
    SKILL_INBOX=$(jq -r '.SKILL_INBOX_TRIAGE // true' "$INTAKE_FILE")
    SKILL_PREP=$(jq -r '.SKILL_MEETING_PREP // true' "$INTAKE_FILE")
    SKILL_DEBRIEF=$(jq -r '.SKILL_MEETING_DEBRIEF // false' "$INTAKE_FILE")
    SKILL_WEEKLY=$(jq -r '.SKILL_WEEKLY_REVIEW // true' "$INTAKE_FILE")
    SKILL_BRAIN=$(jq -r '.SKILL_SECOND_BRAIN // true' "$INTAKE_FILE")
    SKILL_SECURITY=$(jq -r '.SKILL_SECURITY // true' "$INTAKE_FILE")
    
    # Generate cron-config.json for the agent to load
    CRON_OUT="$WORKSPACE/cron-config.json"
    
    cat > "$CRON_OUT" << CRONEOF
{
  "generated": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "timezone_offset": $TZ_OFFSET,
  "jobs": [
    {
      "name": "Start of Day Report",
      "enabled": $SKILL_SOD,
      "session": "main",
      "schedule": { "kind": "cron", "expr": "0 $SOD_HOUR * * 1-5" },
      "payload": { "kind": "systemEvent", "text": "Use sessions_send to send the following message to the group DM session (session key: $GROUP_DM_SESSION_KEY): 'Time for the Start of Day Report. Read skills/start-of-day-report/SKILL.md and follow it. Post the output using the message tool (action=send, channel=$PRIMARY_CHANNEL, target=$GROUP_DM_CH). After posting, reply NO_REPLY.' Then reply NO_REPLY yourself." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "End of Day Report",
      "enabled": $SKILL_EOD,
      "session": "main",
      "schedule": { "kind": "cron", "expr": "0 $EOD_HOUR * * 1-4" },
      "payload": { "kind": "systemEvent", "text": "Use sessions_send to send the following message to the group DM session (session key: $GROUP_DM_SESSION_KEY): 'Time for the End of Day Report. Read skills/end-of-day-report/SKILL.md and follow it. Post the output using the message tool (action=send, channel=$PRIMARY_CHANNEL, target=$GROUP_DM_CH). After posting, reply NO_REPLY.' Then reply NO_REPLY yourself." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Weekly Review & Planning",
      "enabled": $SKILL_WEEKLY,
      "session": "main",
      "schedule": { "kind": "cron", "expr": "0 $EOD_HOUR * * 5" },
      "payload": { "kind": "systemEvent", "text": "Use sessions_send to send the following message to the group DM session (session key: $GROUP_DM_SESSION_KEY): 'Time for the Weekly Review & Planning. Read skills/weekly-review/SKILL.md and follow it. Post the output using the message tool (action=send, channel=$PRIMARY_CHANNEL, target=$GROUP_DM_CH). After posting, reply NO_REPLY.' Then reply NO_REPLY yourself." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Inbox Triage (AM)",
      "enabled": $SKILL_INBOX,
      "session": "isolated",
      "schedule": { "kind": "cron", "expr": "0 $TRIAGE_AM * * 1-5" },
      "payload": { "kind": "agentTurn", "message": "Read skills/inbox-triage/SKILL.md and execute the morning triage.", "timeoutSeconds": 180 },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Inbox Triage (PM)",
      "enabled": $SKILL_INBOX,
      "session": "isolated",
      "schedule": { "kind": "cron", "expr": "30 $TRIAGE_PM * * 1-5" },
      "payload": { "kind": "agentTurn", "message": "Read skills/inbox-triage/SKILL.md and execute the afternoon triage.", "timeoutSeconds": 180 },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Meeting Prep",
      "enabled": $SKILL_PREP,
      "session": "main",
      "schedule": { "kind": "cron", "expr": "0 $PREP_HOUR * * 1-5" },
      "payload": { "kind": "systemEvent", "text": "Use sessions_send to send the following message to the group DM session (session key: $GROUP_DM_SESSION_KEY): 'Time for Meeting Prep. Read skills/meeting-prep/SKILL.md and follow it. Prep tomorrow's calendar. Post the output using the message tool (action=send, channel=$PRIMARY_CHANNEL, target=$GROUP_DM_CH). After posting, reply NO_REPLY.' Then reply NO_REPLY yourself." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Meeting Debrief",
      "enabled": $SKILL_DEBRIEF,
      "session": "main",
      "schedule": { "kind": "cron", "expr": "*/30 $(($TRIAGE_AM + 1))-$EOD_HOUR * * 1-5" },
      "payload": { "kind": "systemEvent", "text": "Use sessions_send to send the following message to the group DM session (session key: $GROUP_DM_SESSION_KEY): 'Time for Meeting Debrief. Read skills/meeting-debrief/SKILL.md and follow it. Post the output using the message tool (action=send, channel=$PRIMARY_CHANNEL, target=$GROUP_DM_CH). After posting, reply NO_REPLY.' Then reply NO_REPLY yourself." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Context Check",
      "enabled": $([ -n "$GROUP_DM_CH" ] && echo "true" || echo "false"),
      "session": "main",
      "schedule": { "kind": "cron", "expr": "0 $(($SOD_HOUR + 4)),$(($SOD_HOUR + 7)) * * 1-5" },
      "payload": { "kind": "systemEvent", "text": "Use sessions_send to send the following message to the group DM session (session key: $GROUP_DM_SESSION_KEY): 'Context check: what is your current context usage %? If at or above 70%, run a checkpoint now (flush state to memory logs and task board) then reply with the result. If below 70%, reply NO_REPLY.' Then reply NO_REPLY yourself." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Second Brain Update",
      "enabled": $SKILL_BRAIN,
      "session": "isolated",
      "schedule": { "kind": "cron", "expr": "30 $(($EOD_HOUR + 1)) * * 6" },
      "payload": { "kind": "agentTurn", "message": "Read skills/second-brain-update/SKILL.md and execute." },
      "delivery": { "mode": "none" }
    },
    {
      "name": "Security Maintenance",
      "enabled": $SKILL_SECURITY,
      "session": "isolated",
      "schedule": { "kind": "cron", "expr": "0 $(($TRIAGE_AM - 1)) * * *" },
      "payload": { "kind": "agentTurn", "message": "Read skills/security-maintenance/SKILL.md and execute." },
      "delivery": { "mode": "none" }
    }
  ]
}
CRONEOF

    # Count enabled
    ENABLED=$(jq '[.jobs[] | select(.enabled == true)] | length' "$CRON_OUT")
    DISABLED=$(jq '[.jobs[] | select(.enabled == false)] | length' "$CRON_OUT")
    echo "  ✓ Generated cron-config.json ($ENABLED enabled, $DISABLED disabled)"
fi

# ──────────────────────────────────────
# Phase 3: Dashboard State (Executive Dashboard)
# ──────────────────────────────────────
echo ""
echo "▸ Phase 3: Generating dashboard state..."

EXEC_NAME=$(jq -r '.EXECUTIVE_FIRST_NAME // "Executive"' "$INTAKE_FILE")
COMPANY=$(jq -r '.COMPANY_NAME // "Company"' "$INTAKE_FILE")
MISSION=$(jq -r '.COMPANY_MISSION // ""' "$INTAKE_FILE")
GOAL1=$(jq -r '.GOAL_1_TITLE // ""' "$INTAKE_FILE")
GOAL2=$(jq -r '.GOAL_2_TITLE // ""' "$INTAKE_FILE")
GOAL3=$(jq -r '.GOAL_3_TITLE // ""' "$INTAKE_FILE")

DASH_OUT="$WORKSPACE/dashboard-state.json"

# Build bigThree array from goals
BIG_THREE="[]"
[ -n "$GOAL1" ] && BIG_THREE=$(echo "$BIG_THREE" | jq --arg t "$GOAL1" '. + [{"id":"goal-1","title":$t,"status":"yellow","note":"Just getting started"}]')
[ -n "$GOAL2" ] && BIG_THREE=$(echo "$BIG_THREE" | jq --arg t "$GOAL2" '. + [{"id":"goal-2","title":$t,"status":"yellow","note":"Just getting started"}]')
[ -n "$GOAL3" ] && BIG_THREE=$(echo "$BIG_THREE" | jq --arg t "$GOAL3" '. + [{"id":"goal-3","title":$t,"status":"yellow","note":"Just getting started"}]')

jq -n \
    --arg mission "$MISSION" \
    --argjson bigThree "$BIG_THREE" \
    '{
        mission: $mission,
        bigThree: $bigThree,
        hoursSavedConfig: {
            "start-of-day-report": 30,
            "end-of-day-report": 30,
            "weekly-review-and-planning": 45,
            "inbox-triage": 15,
            "meeting-debrief": 20,
            "meeting-prep": 20,
            "second-brain-update": 30,
            "security-maintenance": 15
        },
        kpis: {},
        northStar: null,
        updatedAt: now | strftime("%Y-%m-%dT%H:%M:%SZ")
    }' > "$DASH_OUT"

echo "  ✓ Generated dashboard-state.json"

# ──────────────────────────────────────
# Phase 4: Environment Config (Executive Dashboard)
# ──────────────────────────────────────
echo ""
echo "▸ Phase 4: Generating dashboard environment..."

DASH_ENV="$WORKSPACE/projects/executive-dashboard/.env.local"
mkdir -p "$WORKSPACE/projects/executive-dashboard"

cat > "$DASH_ENV" << ENVEOF
# Executive Dashboard — Theme Config
# Generated by atlas-ea-agent onboarding
NEXT_PUBLIC_APP_NAME=Executive Dashboard
NEXT_PUBLIC_ORG_NAME=$COMPANY
ENVEOF

echo "  ✓ Generated .env.local for Executive Dashboard"

# ──────────────────────────────────────
# Summary
# ──────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ Config Generation Complete"
echo "═══════════════════════════════════════════"
echo ""
echo "Generated files:"
echo "  • Workspace .md files — tokens replaced with real values"
echo "  • cron-config.json — ready to load into OpenClaw"
echo "  • dashboard-state.json — Executive Dashboard initial state"
echo "  • .env.local — Dashboard theme config"
echo ""
echo "Next: Agent will register cron jobs and run validation."
echo ""
