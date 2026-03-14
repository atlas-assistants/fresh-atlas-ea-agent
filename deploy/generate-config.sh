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

# ── Alias handling: intake field names that don't match template tokens ──
# ATLAS_SUPPORT_USER_ID (intake) → [ATLAS_SUPPORT_CHANNEL_ID] (template)
ALIAS_VALUE=$(jq -r '.ATLAS_SUPPORT_USER_ID // ""' "$INTAKE_FILE")
if [ -n "$ALIAS_VALUE" ]; then
    found=$(grep -rl '\[ATLAS_SUPPORT_CHANNEL_ID\]' "$WORKSPACE"/*.md "$WORKSPACE"/second-brain/*.md 2>/dev/null || true)
    if [ -n "$found" ]; then
        escaped_alias=$(printf '%s\n' "$ALIAS_VALUE" | sed 's/[&/\]/\\&/g')
        echo "$found" | while read -r file; do
            sed -i "s/\[ATLAS_SUPPORT_CHANNEL_ID\]/$escaped_alias/g" "$file"
        done
        REPLACED=$((REPLACED + 1))
        echo "  ✓ [ATLAS_SUPPORT_CHANNEL_ID] → $ALIAS_VALUE (via ATLAS_SUPPORT_USER_ID alias)"
    fi
fi

# ── Special handling: TEAM_CONTEXT (multi-line safe) ──
# The Phase 1 sed loop can't handle multi-line values safely.
# TEAM_CONTEXT is free text from the client describing their team.
TEAM_CONTEXT=$(jq -r '.TEAM_CONTEXT // ""' "$INTAKE_FILE")
if [ -n "$TEAM_CONTEXT" ]; then
    for tf in "$WORKSPACE"/second-brain/TEAM.md "$WORKSPACE"/TEAM.md; do
        [ -f "$tf" ] || continue
        if grep -q '\[TEAM_CONTEXT\]' "$tf"; then
            awk -v replacement="$TEAM_CONTEXT" '{gsub(/\[TEAM_CONTEXT\]/, replacement); print}' "$tf" > "${tf}.tmp" && mv "${tf}.tmp" "$tf"
            echo "  ✓ [TEAM_CONTEXT] → (team context injected) in $(basename "$tf")"
        fi
    done
fi

# ──────────────────────────────────────
# Phase 1b: Dashboard & Schema Token Replacement
# ──────────────────────────────────────
# Replace [EXECUTIVE_NAME], [EA_NAME], [AGENT_NAME] in dashboard source files
# and fix the SQLite trigger that was created with the literal token.
echo ""
echo "▸ Phase 1b: Replacing tokens in dashboard source & DB schema..."

EXEC_NAME_VAL=$(jq -r '.EXECUTIVE_NAME // ""' "$INTAKE_FILE")
EA_NAME_VAL=$(jq -r '.EA_NAME // ""' "$INTAKE_FILE")
AGENT_NAME_VAL_EARLY=$(jq -r '.AGENT_NAME // ""' "$INTAKE_FILE")

DASH_SRC="$WORKSPACE/executive-dashboard/src"
DASH_REPLACED=0

if [ -d "$DASH_SRC" ]; then
    for token_key in EXECUTIVE_NAME EA_NAME AGENT_NAME; do
        case "$token_key" in
            EXECUTIVE_NAME) token_val="$EXEC_NAME_VAL" ;;
            EA_NAME)        token_val="$EA_NAME_VAL" ;;
            AGENT_NAME)     token_val="$AGENT_NAME_VAL_EARLY" ;;
        esac
        [ -z "$token_val" ] && continue

        escaped_val=$(printf '%s\n' "$token_val" | sed 's/[&/\]/\\&/g')
        found=$(grep -rl "\[$token_key\]" "$DASH_SRC" 2>/dev/null || true)
        if [ -n "$found" ]; then
            echo "$found" | while read -r file; do
                sed -i "s/\[$token_key\]/$escaped_val/g" "$file"
            done
            DASH_REPLACED=$((DASH_REPLACED + 1))
            echo "  ✓ [$token_key] → $token_val (dashboard)"
        fi
    done
    echo "  Dashboard tokens replaced: $DASH_REPLACED"
else
    echo "  · Dashboard source not found at $DASH_SRC, skipping"
fi

# Fix the SQLite trigger in tasks.db (created by init-databases.sh with literal [AGENT_NAME])
TASKS_DB="$WORKSPACE/db/tasks.db"
if [ -f "$TASKS_DB" ] && [ -n "$AGENT_NAME_VAL_EARLY" ]; then
    escaped_agent=$(printf '%s\n' "$AGENT_NAME_VAL_EARLY" | sed "s/'/''/g")
    sqlite3 "$TASKS_DB" "
        DROP TRIGGER IF EXISTS tasks_activity_log;
        CREATE TRIGGER tasks_activity_log AFTER UPDATE OF status ON tasks
        BEGIN
          INSERT INTO activity_log (entity_type, entity_id, action, details, actor)
          VALUES ('task', NEW.id, 'status_changed', NEW.title || ': ' || OLD.status || ' -> ' || NEW.status, '$escaped_agent');
        END;
    "
    echo "  ✓ Updated tasks_activity_log trigger → actor='$AGENT_NAME_VAL_EARLY'"
elif [ ! -f "$TASKS_DB" ]; then
    echo "  · tasks.db not found, trigger will use [AGENT_NAME] token from schema"
fi

# ──────────────────────────────────────
# Phase 1c: Skill File Token Replacement
# ──────────────────────────────────────
# Phase 1 skips skills/ — skill SKILL.md files use their own set of tokens
# that must be replaced with intake values and derived constants.
echo ""
echo "▸ Phase 1c: Replacing tokens in skill files..."

SKILL_EXEC_FIRST=$(jq -r '.EXECUTIVE_FIRST_NAME // ""' "$INTAKE_FILE")
SKILL_EA_FIRST=$(jq -r '.EA_FIRST_NAME // .EA_NAME // ""' "$INTAKE_FILE")
SKILL_AGENT_NAME=$(jq -r '.AGENT_NAME // ""' "$INTAKE_FILE")
SKILL_TZ_ABBREV=$(jq -r '.EXECUTIVE_TIMEZONE // ""' "$INTAKE_FILE")
SKILL_TZ_IANA=$(jq -r '.EXECUTIVE_TIMEZONE_IANA // ""' "$INTAKE_FILE")
SKILL_PRIMARY_CH=$(jq -r '.PRIMARY_CHANNEL // "slack"' "$INTAKE_FILE")
SKILL_EXEC_CH=$(jq -r '.EXECUTIVE_CHANNEL_ID // ""' "$INTAKE_FILE")
# Delivery target: executive's 1:1 DM (group DM configured manually post-deploy)
SKILL_DELIVERY_ID="$SKILL_EXEC_CH"
# Container workspace root (always the same inside the OpenClaw Docker image)
CONTAINER_WORKSPACE_ROOT="/home/node/.openclaw/workspace"

SKILL_FILE_COUNT=0
for SKILL_FILE in "$WORKSPACE"/skills/*/SKILL.md; do
    [ -f "$SKILL_FILE" ] || continue

    [ -n "$SKILL_EXEC_FIRST" ] && sed -i "s/\[EXECUTIVE_FIRST_NAME\]/$SKILL_EXEC_FIRST/g" "$SKILL_FILE"
    [ -n "$SKILL_EA_FIRST" ]   && sed -i "s/\[EA_FIRST_NAME\]/$SKILL_EA_FIRST/g" "$SKILL_FILE"
    [ -n "$SKILL_AGENT_NAME" ] && sed -i "s/\[AGENT_NAME\]/$SKILL_AGENT_NAME/g" "$SKILL_FILE"
    [ -n "$SKILL_TZ_ABBREV" ]  && sed -i "s/\[CLIENT_TZ_ABBREV\]/$SKILL_TZ_ABBREV/g" "$SKILL_FILE"
    [ -n "$SKILL_TZ_IANA" ]    && sed -i "s|\[CLIENT_TIMEZONE\]|$SKILL_TZ_IANA|g" "$SKILL_FILE"
    sed -i "s/\[PRIMARY_CHANNEL\]/$SKILL_PRIMARY_CH/g" "$SKILL_FILE"
    sed -i "s|\[WORKSPACE_ROOT\]|$CONTAINER_WORKSPACE_ROOT|g" "$SKILL_FILE"
    [ -n "$SKILL_DELIVERY_ID" ] && sed -i "s/\[GROUP_DM_CHANNEL_ID\]/$SKILL_DELIVERY_ID/g" "$SKILL_FILE"

    SKILL_FILE_COUNT=$((SKILL_FILE_COUNT + 1))
done
echo "  ✓ Replaced tokens in $SKILL_FILE_COUNT skill files"

# ──────────────────────────────────────
# Phase 2: Generate register-crons.sh
# ──────────────────────────────────────
# Reads skill.json metadata from each skill directory + intake values,
# generates an executable script of `openclaw cron add` CLI commands.
echo ""
echo "▸ Phase 2: Generating cron registration script..."

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"

# Read IANA timezone (required for v1.1+ intake)
CLIENT_TZ=$(jq -r '.EXECUTIVE_TIMEZONE_IANA // ""' "$INTAKE_FILE")
if [ -z "$CLIENT_TZ" ]; then
    echo "  ✗ ERROR: EXECUTIVE_TIMEZONE_IANA is required in intake values."
    echo "    Example: \"America/New_York\", \"America/Denver\", \"Europe/London\""
    echo "    Update your intake-values.json and re-run."
    exit 1
fi

EXEC_CHANNEL_ID=$(jq -r '.EXECUTIVE_CHANNEL_ID // ""' "$INTAKE_FILE")
PRIMARY_CHANNEL=$(jq -r '.PRIMARY_CHANNEL // "slack"' "$INTAKE_FILE")
AGENT_NAME_VAL=$(jq -r '.AGENT_NAME // "Agent"' "$INTAKE_FILE")

# Atlas monitoring channel (optional — for atlas-health-check and security-maintenance skills)
ATLAS_SLACK_CH=$(jq -r '.ATLAS_SLACK_CHANNEL_ID // ""' "$INTAKE_FILE")

# Delivery target: always the executive's 1:1 DM by default.
# Group DM delivery (exec + EA + agent) is configured manually post-deploy
# if the client has an EA and wants a shared channel.
DELIVERY_TARGET_ID="$EXEC_CHANNEL_ID"

if [ -z "$DELIVERY_TARGET_ID" ]; then
    echo "  ⚠ WARNING: No EXECUTIVE_CHANNEL_ID in intake — relay crons will have empty targets."
    echo "    Fix: add EXECUTIVE_CHANNEL_ID to intake-values.json and re-run generate-config.sh"
fi

DELIVERY_TARGET_LC=$(echo "$DELIVERY_TARGET_ID" | tr '[:upper:]' '[:lower:]')
case "$PRIMARY_CHANNEL" in
    slack)      DM_SESSION_KEY="agent:main:slack:dm:${DELIVERY_TARGET_LC}" ;;
    telegram)   DM_SESSION_KEY="agent:main:telegram:dm:${DELIVERY_TARGET_LC}" ;;
    whatsapp)   DM_SESSION_KEY="agent:main:whatsapp:dm:${DELIVERY_TARGET_LC}" ;;
    discord)    DM_SESSION_KEY="agent:main:discord:channel:${DELIVERY_TARGET_LC}" ;;
    *)          DM_SESSION_KEY="agent:main:${PRIMARY_CHANNEL}:dm:${DELIVERY_TARGET_LC}" ;;
esac

# Read local time schedule overrides from intake (HH:MM format)
SOD_TIME=$(jq -r '.SOD_LOCAL_TIME // "07:00"' "$INTAKE_FILE")
EOD_TIME=$(jq -r '.EOD_LOCAL_TIME // "16:00"' "$INTAKE_FILE")
TRIAGE_AM_TIME=$(jq -r '.TRIAGE_AM_LOCAL_TIME // "06:00"' "$INTAKE_FILE")
TRIAGE_PM_TIME=$(jq -r '.TRIAGE_PM_LOCAL_TIME // "15:30"' "$INTAKE_FILE")
PREP_TIME=$(jq -r '.MEETING_PREP_LOCAL_TIME // "15:00"' "$INTAKE_FILE")
DEBRIEF_START=$(jq -r '.MEETING_DEBRIEF_START // "07:00"' "$INTAKE_FILE")
DEBRIEF_END=$(jq -r '.MEETING_DEBRIEF_END // "18:00"' "$INTAKE_FILE")

# Read 5-slot model configuration
# PRIMARY_MODEL: DM conversations, main session skills (SOD, EOD, Weekly)
# BACKGROUND_MODEL: isolated cron jobs (triage, news, security, health check)
# HEARTBEAT_MODEL: periodic context check-ins
# COMPACTION_MODEL: context window compression
# FALLBACK_MODELS: failover chain (comma-separated or JSON array)
PRIMARY_MODEL=$(jq -r '.PRIMARY_MODEL // "anthropic/claude-sonnet-4-6"' "$INTAKE_FILE")
BACKGROUND_MODEL=$(jq -r '.BACKGROUND_MODEL // "anthropic/claude-sonnet-4-6"' "$INTAKE_FILE")
HEARTBEAT_MODEL=$(jq -r '.HEARTBEAT_MODEL // "anthropic/claude-haiku-4-5"' "$INTAKE_FILE")
COMPACTION_MODEL=$(jq -r '.COMPACTION_MODEL // "anthropic/claude-sonnet-4-6"' "$INTAKE_FILE")
# FALLBACK_MODELS can be a JSON array or comma-separated string
FALLBACK_MODELS_RAW=$(jq -c '.FALLBACK_MODELS // empty' "$INTAKE_FILE" 2>/dev/null || echo "")
if echo "$FALLBACK_MODELS_RAW" | jq -e 'type == "array"' &>/dev/null; then
    FALLBACK_MODELS_JSON="$FALLBACK_MODELS_RAW"
elif [ -n "$FALLBACK_MODELS_RAW" ]; then
    # Convert comma-separated string to JSON array
    FALLBACK_MODELS_JSON=$(echo "$FALLBACK_MODELS_RAW" | tr -d '"' | tr ',' '\n' | sed 's/^ *//;s/ *$//' | jq -R . | jq -s .)
else
    FALLBACK_MODELS_JSON="[]"
fi

# Backward compat: map legacy 2-tier fields if new 5-slot fields are missing
if [ "$PRIMARY_MODEL" = "anthropic/claude-sonnet-4-6" ]; then
    LEGACY_PREMIUM=$(jq -r '.PREMIUM_MODEL // ""' "$INTAKE_FILE")
    [ -n "$LEGACY_PREMIUM" ] && PRIMARY_MODEL="$LEGACY_PREMIUM"
fi
if [ "$BACKGROUND_MODEL" = "anthropic/claude-sonnet-4-6" ]; then
    LEGACY_STANDARD=$(jq -r '.STANDARD_MODEL // ""' "$INTAKE_FILE")
    [ -n "$LEGACY_STANDARD" ] && BACKGROUND_MODEL="$LEGACY_STANDARD"
fi

# Helper: convert HH:MM to cron hour and minute
parse_hour() { echo "${1%%:*}" | sed 's/^0\(.\)/\1/'; }
parse_min()  { local m="${1##*:}"; m="${m#0}"; echo "${m:-0}"; }

CRON_OUT="$WORKSPACE/register-crons.sh"
ENABLED_COUNT=0
DISABLED_COUNT=0

# Write script preamble
cat > "$CRON_OUT" << 'PREAMBLE'
#!/usr/bin/env bash
# register-crons.sh — Generated by atlas-ea-agent generate-config.sh
# Run inside the OpenClaw container to register all cron jobs.
# Re-running is safe: clears existing jobs first, then re-registers.
set -euo pipefail

echo "Clearing existing cron jobs..."
EXISTING=$(openclaw cron list --json 2>/dev/null || echo "[]")
for JOB_ID in $(echo "$EXISTING" | jq -r '.[].id // empty' 2>/dev/null); do
    openclaw cron remove "$JOB_ID" 2>/dev/null && echo "  Removed: $JOB_ID" || true
done

echo ""
echo "Registering cron jobs..."
PREAMBLE

# Append generated timestamp
printf '\n# Generated: %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$CRON_OUT"

# ── Process each skill.json ──
SKILL_JSONS=("$WORKSPACE"/skills/*/skill.json)
if [ ! -f "${SKILL_JSONS[0]:-}" ]; then
    echo "  ⚠ No skill.json files found in $WORKSPACE/skills/"
else
for SKILL_JSON in "${SKILL_JSONS[@]}"; do
    [ -f "$SKILL_JSON" ] || continue
    SKILL_DIR=$(dirname "$SKILL_JSON")
    SKILL_DIRNAME=$(basename "$SKILL_DIR")

    SKILL_ID=$(jq -r '.id' "$SKILL_JSON")
    SKILL_SESSION=$(jq -r '.session' "$SKILL_JSON")
    SKILL_PAYLOAD=$(jq -r '.payload_kind' "$SKILL_JSON")
    SKILL_MODEL_TIER=$(jq -r '.model_tier // ""' "$SKILL_JSON")
    # Resolve model tier to actual model ID
    # premium → PRIMARY_MODEL (main session, high-stakes skills)
    # standard → BACKGROUND_MODEL (isolated cron jobs)
    # fallback to legacy .model field in skill.json
    case "$SKILL_MODEL_TIER" in
        premium)  SKILL_MODEL="$PRIMARY_MODEL" ;;
        standard) SKILL_MODEL="$BACKGROUND_MODEL" ;;
        *)        SKILL_MODEL=$(jq -r '.model // ""' "$SKILL_JSON") ;;
    esac
    SKILL_DELIVERY_TARGET=$(jq -r '.delivery.target // "none"' "$SKILL_JSON")
    SKILL_DELIVERY_MODE=$(jq -r '.delivery.mode // "none"' "$SKILL_JSON")
    INTAKE_FLAG=$(jq -r '.intake_flag // ""' "$SKILL_JSON")
    TIMEOUT_SEC=$(jq -r '.timeout_seconds // ""' "$SKILL_JSON")
    HAS_JOBS_ARRAY=$(jq 'has("jobs")' "$SKILL_JSON")

    # Check if skill is enabled via intake flag
    ENABLED="true"
    if [ -n "$INTAKE_FLAG" ]; then
        ENABLED=$(jq -r --arg flag "$INTAKE_FLAG" 'if has($flag) then .[$flag] else true end' "$INTAKE_FILE")
    fi

    if [ "$ENABLED" != "true" ]; then
        DISABLED_COUNT=$((DISABLED_COUNT + 1))
        echo "  · Skipped $SKILL_ID (disabled)"
        continue
    fi

    # Skip atlas-targeted skills if no Atlas Slack channel is configured
    if [ "$SKILL_DELIVERY_TARGET" = "atlas" ] && [ -z "$ATLAS_SLACK_CH" ]; then
        DISABLED_COUNT=$((DISABLED_COUNT + 1))
        echo "  · Skipped $SKILL_ID (no ATLAS_SLACK_CHANNEL_ID in intake)"
        continue
    fi

    # ── Multi-job skills (e.g., inbox-triage AM/PM) ──
    if [ "$HAS_JOBS_ARRAY" = "true" ]; then
        JOB_COUNT=$(jq '.jobs | length' "$SKILL_JSON")
        for i in $(seq 0 $((JOB_COUNT - 1))); do
            JOB_SUFFIX=$(jq -r ".jobs[$i].suffix" "$SKILL_JSON")
            JOB_NAME=$(jq -r ".jobs[$i].name" "$SKILL_JSON")
            JOB_CRON=$(jq -r ".jobs[$i].default_schedule.cron" "$SKILL_JSON")

            # Apply local time overrides based on suffix
            case "$JOB_SUFFIX" in
                am) OVERRIDE_TIME="$TRIAGE_AM_TIME" ;;
                pm) OVERRIDE_TIME="$TRIAGE_PM_TIME" ;;
                *)  OVERRIDE_TIME="" ;;
            esac
            if [ -n "$OVERRIDE_TIME" ]; then
                OH=$(parse_hour "$OVERRIDE_TIME")
                OM=$(parse_min "$OVERRIDE_TIME")
                CRON_TAIL=$(echo "$JOB_CRON" | awk '{print $3, $4, $5}')
                JOB_CRON="$OM $OH $CRON_TAIL"
            fi

            # Build command
            {
                printf '\necho "  → %s"\n' "$JOB_NAME"
                printf 'openclaw cron add \\\n'
                printf '  --name "%s" \\\n' "$JOB_NAME"
                printf '  --cron "%s" \\\n' "$JOB_CRON"
                printf '  --tz "%s" \\\n' "$CLIENT_TZ"
                printf '  --session %s' "$SKILL_SESSION"

                if [ "$SKILL_DELIVERY_TARGET" = "atlas" ] && [ -n "$ATLAS_SLACK_CH" ] && [ "$SKILL_PAYLOAD" = "agentTurn" ]; then
                    printf ' \\\n  --message "Read skills/%s/SKILL.md and execute the %s run. Post your report using the message tool (action=send, channel=slack, target=%s)."' "$SKILL_DIRNAME" "$JOB_SUFFIX" "$ATLAS_SLACK_CH"
                    if [ -n "$TIMEOUT_SEC" ] && [ "$TIMEOUT_SEC" != "null" ]; then
                        printf ' \\\n  --timeout-seconds %s' "$TIMEOUT_SEC"
                    fi
                elif [ "$SKILL_PAYLOAD" = "agentTurn" ]; then
                    printf ' \\\n  --message "Read skills/%s/SKILL.md and execute the %s triage."' "$SKILL_DIRNAME" "$JOB_SUFFIX"
                    if [ -n "$TIMEOUT_SEC" ] && [ "$TIMEOUT_SEC" != "null" ]; then
                        printf ' \\\n  --timeout-seconds %s' "$TIMEOUT_SEC"
                    fi
                fi

                if [ "$SKILL_SESSION" = "isolated" ] && { [ "$SKILL_DELIVERY_MODE" = "none" ] || [ "$SKILL_DELIVERY_TARGET" = "atlas" ]; }; then
                    printf ' \\\n  --no-deliver'
                fi

                if [ -n "$SKILL_MODEL" ] && [ "$SKILL_MODEL" != "null" ]; then
                    printf ' \\\n  --model "%s"' "$SKILL_MODEL"
                fi
                printf '\n'
            } >> "$CRON_OUT"
            ENABLED_COUNT=$((ENABLED_COUNT + 1))
        done
    else
        # ── Single-job skill ──
        JOB_NAME=$(jq -r '.name' "$SKILL_JSON")
        JOB_CRON=$(jq -r '.default_schedule.cron' "$SKILL_JSON")

        # Apply local time overrides based on skill ID
        case "$SKILL_ID" in
            start-of-day-report)
                OH=$(parse_hour "$SOD_TIME"); OM=$(parse_min "$SOD_TIME")
                CRON_TAIL=$(echo "$JOB_CRON" | awk '{print $3, $4, $5}')
                JOB_CRON="$OM $OH $CRON_TAIL"
                ;;
            end-of-day-report)
                OH=$(parse_hour "$EOD_TIME"); OM=$(parse_min "$EOD_TIME")
                CRON_TAIL=$(echo "$JOB_CRON" | awk '{print $3, $4, $5}')
                JOB_CRON="$OM $OH $CRON_TAIL"
                ;;
            weekly-review)
                OH=$(parse_hour "$EOD_TIME"); OM=$(parse_min "$EOD_TIME")
                CRON_TAIL=$(echo "$JOB_CRON" | awk '{print $3, $4, $5}')
                JOB_CRON="$OM $OH $CRON_TAIL"
                ;;
            meeting-prep)
                OH=$(parse_hour "$PREP_TIME"); OM=$(parse_min "$PREP_TIME")
                CRON_TAIL=$(echo "$JOB_CRON" | awk '{print $3, $4, $5}')
                JOB_CRON="$OM $OH $CRON_TAIL"
                ;;
            meeting-debrief)
                SH=$(parse_hour "$DEBRIEF_START"); EH=$(parse_hour "$DEBRIEF_END")
                INTERVAL=$(echo "$JOB_CRON" | awk '{print $1}')
                CRON_TAIL=$(echo "$JOB_CRON" | awk '{print $3, $4, $5}')
                JOB_CRON="$INTERVAL $SH-$EH $CRON_TAIL"
                ;;
        esac

        # Build command
        {
            printf '\necho "  → %s"\n' "$JOB_NAME"
            printf 'openclaw cron add \\\n'
            printf '  --name "%s" \\\n' "$JOB_NAME"
            printf '  --cron "%s" \\\n' "$JOB_CRON"
            printf '  --tz "%s" \\\n' "$CLIENT_TZ"
            printf '  --session %s' "$SKILL_SESSION"

            if [ "$SKILL_DELIVERY_TARGET" = "atlas" ] && [ -n "$ATLAS_SLACK_CH" ] && [ "$SKILL_PAYLOAD" = "agentTurn" ]; then
                printf ' \\\n  --message "Read skills/%s/SKILL.md and execute. Post your report using the message tool (action=send, channel=slack, target=%s)."' "$SKILL_DIRNAME" "$ATLAS_SLACK_CH"
                if [ -n "$TIMEOUT_SEC" ] && [ "$TIMEOUT_SEC" != "null" ]; then
                    printf ' \\\n  --timeout-seconds %s' "$TIMEOUT_SEC"
                fi
            elif [ "$SKILL_PAYLOAD" = "systemEvent" ] && [ "$SKILL_DELIVERY_MODE" = "relay" ]; then
                printf ' \\\n  --system-event "Use sessions_send to send the following message to the DM session (session key: %s): '"'"'Time for %s. Read skills/%s/SKILL.md and follow it. Post the output using the message tool (action=send, channel=%s, target=%s). After posting, reply NO_REPLY.'"'"' Then reply NO_REPLY yourself."' \
                    "$DM_SESSION_KEY" "$JOB_NAME" "$SKILL_DIRNAME" "$PRIMARY_CHANNEL" "$DELIVERY_TARGET_ID"
            elif [ "$SKILL_PAYLOAD" = "agentTurn" ]; then
                printf ' \\\n  --message "Read skills/%s/SKILL.md and execute."' "$SKILL_DIRNAME"
                if [ -n "$TIMEOUT_SEC" ] && [ "$TIMEOUT_SEC" != "null" ]; then
                    printf ' \\\n  --timeout-seconds %s' "$TIMEOUT_SEC"
                fi
            fi

            if [ "$SKILL_SESSION" = "isolated" ] && { [ "$SKILL_DELIVERY_MODE" = "none" ] || [ "$SKILL_DELIVERY_TARGET" = "atlas" ]; }; then
                printf ' \\\n  --no-deliver'
            fi

            if [ -n "$SKILL_MODEL" ] && [ "$SKILL_MODEL" != "null" ]; then
                printf ' \\\n  --model "%s"' "$SKILL_MODEL"
            fi
            printf '\n'
        } >> "$CRON_OUT"
        ENABLED_COUNT=$((ENABLED_COUNT + 1))
    fi

    echo "  ✓ $SKILL_ID"
done
fi

# ── Infrastructure jobs (no skill.json) ──

# Context Check — only if a delivery target (group DM or exec DM) is configured
if [ -n "$DELIVERY_TARGET_ID" ]; then
    SOD_H=$(parse_hour "$SOD_TIME")
    CTX_H1=$(( SOD_H + 4 ))
    CTX_H2=$(( SOD_H + 7 ))

    cat >> "$CRON_OUT" << CTXEOF

echo "  → Context Check"
openclaw cron add \\
  --name "Context Check" \\
  --cron "0 $CTX_H1,$CTX_H2 * * 1-5" \\
  --tz "$CLIENT_TZ" \\
  --session main \\
  --system-event "Use sessions_send to send the following message to the DM session (session key: $DM_SESSION_KEY): 'Context check: what is your current context usage %? If at or above 70%, run a checkpoint now (flush state to memory logs and task board) then reply with the result. If below 70%, reply NO_REPLY.' Then reply NO_REPLY yourself." \\
  --model "$BACKGROUND_MODEL"

CTXEOF
    ENABLED_COUNT=$((ENABLED_COUNT + 1))
    echo "  ✓ context-check (infrastructure)"
fi

# ── Script footer ──
cat >> "$CRON_OUT" << 'FOOTER'

echo ""
echo "Done. Registered jobs:"
openclaw cron list 2>/dev/null || echo "  (could not list — check gateway status)"
FOOTER

chmod +x "$CRON_OUT"
echo ""
echo "  ✓ Generated register-crons.sh ($ENABLED_COUNT enabled, $DISABLED_COUNT disabled)"

# ──────────────────────────────────────
# Phase 2b: Write Model Config to openclaw.json
# ──────────────────────────────────────
# Sets primary model, fallbacks, heartbeat model, and compaction model
# in the OpenClaw gateway config. These take effect on next gateway restart.
echo ""
echo "▸ Phase 2b: Writing model configuration to openclaw.json..."

OPENCLAW_CONFIG="${WORKSPACE%/workspace}/openclaw.json"

if [ -f "$OPENCLAW_CONFIG" ]; then
    jq --arg primary "$PRIMARY_MODEL" \
       --arg hb "$HEARTBEAT_MODEL" \
       --arg comp "$COMPACTION_MODEL" \
       --argjson fallback "$FALLBACK_MODELS_JSON" \
       '.agents.defaults.model.primary = $primary |
        .agents.defaults.model.fallbacks = $fallback |
        .agents.defaults.heartbeat.model = $hb |
        .agents.defaults.compaction.model = $comp' \
        "$OPENCLAW_CONFIG" > "${OPENCLAW_CONFIG}.tmp" && mv "${OPENCLAW_CONFIG}.tmp" "$OPENCLAW_CONFIG"

    echo "  ✓ PRIMARY_MODEL   → $PRIMARY_MODEL"
    echo "  ✓ FALLBACK_MODELS → $(echo "$FALLBACK_MODELS_JSON" | jq -r 'join(", ")')"
    echo "  ✓ HEARTBEAT_MODEL → $HEARTBEAT_MODEL"
    echo "  ✓ COMPACTION_MODEL → $COMPACTION_MODEL"
    echo "  (BACKGROUND_MODEL → $BACKGROUND_MODEL — applied per-cron via --model flag)"
else
    echo "  · openclaw.json not found at $OPENCLAW_CONFIG — model config will be set manually"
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
            "meeting-prep": 20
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

DASH_ENV="$WORKSPACE/executive-dashboard/.env.local"
mkdir -p "$WORKSPACE/executive-dashboard"

SESSION_SECRET=$(openssl rand -base64 32)

cat > "$DASH_ENV" << ENVEOF
# Executive Dashboard — Theme Config
# Generated by atlas-ea-agent onboarding
NEXT_PUBLIC_APP_NAME=Executive Dashboard
NEXT_PUBLIC_ORG_NAME=$COMPANY

# Workspace path (dashboard reads SQLite DBs from here)
WORKSPACE_PATH=$WORKSPACE

# Session auth (users seeded by setup-dashboard.sh)
SESSION_SECRET=$SESSION_SECRET
SESSION_COOKIE_NAME=atlas-dashboard-session
SESSION_DURATION_DAYS=30
ENVEOF

# If DOCKER_COMPOSE_DIR is set (Docker deployment), add it to .env.local
# so the dashboard routes openclaw CLI calls through the container
if [ -n "${DOCKER_COMPOSE_DIR:-}" ]; then
    cat >> "$DASH_ENV" << DKREOF

# Docker client — dashboard routes openclaw CLI calls through the container
DOCKER_COMPOSE_DIR=$DOCKER_COMPOSE_DIR
DKREOF
    echo "  Set DOCKER_COMPOSE_DIR=$DOCKER_COMPOSE_DIR"
fi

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
echo "  • Dashboard source — [EXECUTIVE_NAME], [EA_NAME], [AGENT_NAME] replaced"
echo "  • tasks.db trigger — actor personalized"
echo "  • register-crons.sh — run inside container to register all cron jobs"
echo "  • dashboard-state.json — Executive Dashboard initial state"
echo "  • .env.local — Dashboard theme config"
echo ""
echo "Next: Run register-crons.sh inside the OpenClaw container to register jobs."
echo ""
