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
    
    # Replace in all .md files in workspace root + brain/ tree (not skills — Phase 1c handles those)
    found=$(grep -rl "\[$key\]" "$WORKSPACE"/*.md "$WORKSPACE"/brain/*.md "$WORKSPACE"/brain/knowledge/*.md "$WORKSPACE"/brain/projects/*.md 2>/dev/null || true)
    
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

# ── Atlas Support Contacts (array or legacy single-contact) ──
# Supports two intake formats:
#   New:    ATLAS_SUPPORT_CONTACTS: [{ name, channel_id, role }, ...]
#   Legacy: ATLAS_SUPPORT_NAME + ATLAS_SUPPORT_CHANNEL_ID (single contact)
# Both are normalized to an array, then rendered into template markers.

HAS_CONTACTS_ARRAY=$(jq 'has("ATLAS_SUPPORT_CONTACTS") and (.ATLAS_SUPPORT_CONTACTS | type == "array") and (.ATLAS_SUPPORT_CONTACTS | length > 0)' "$INTAKE_FILE")

if [ "$HAS_CONTACTS_ARRAY" = "true" ]; then
    # New format: read array directly
    CONTACTS_JSON=$(jq -c '.ATLAS_SUPPORT_CONTACTS' "$INTAKE_FILE")
    echo "  ✓ Found ATLAS_SUPPORT_CONTACTS array ($(echo "$CONTACTS_JSON" | jq 'length') contacts)"
else
    # Legacy format: build single-element array from old fields
    LEGACY_NAME=$(jq -r '.ATLAS_SUPPORT_NAME // ""' "$INTAKE_FILE")
    LEGACY_ID=$(jq -r '.ATLAS_SUPPORT_CHANNEL_ID // .ATLAS_SUPPORT_USER_ID // ""' "$INTAKE_FILE")
    if [ -n "$LEGACY_NAME" ] && [ -n "$LEGACY_ID" ]; then
        CONTACTS_JSON=$(jq -n --arg name "$LEGACY_NAME" --arg cid "$LEGACY_ID" \
            '[{"name": $name, "channel_id": $cid, "role": "Primary"}]')
        echo "  ✓ Legacy support contact: $LEGACY_NAME → converted to array"
    else
        CONTACTS_JSON="[]"
        echo "  ⚠ No Atlas support contacts found in intake"
    fi
fi

# Render contacts into brain/knowledge/atlas.md (<!-- ATLAS_SUPPORT_CONTACTS --> marker)
ATLAS_BRAIN="$WORKSPACE/brain/knowledge/atlas.md"
if [ -f "$ATLAS_BRAIN" ] && grep -q '<!-- ATLAS_SUPPORT_CONTACTS -->' "$ATLAS_BRAIN"; then
    CONTACT_BLOCK=""
    CONTACT_COUNT=$(echo "$CONTACTS_JSON" | jq 'length')
    for cidx in $(seq 0 $((CONTACT_COUNT - 1))); do
        C_NAME=$(echo "$CONTACTS_JSON" | jq -r ".[$cidx].name")
        C_ID=$(echo "$CONTACTS_JSON" | jq -r ".[$cidx].channel_id")
        C_ROLE=$(echo "$CONTACTS_JSON" | jq -r ".[$cidx].role // \"Support\"")
        CONTACT_BLOCK="${CONTACT_BLOCK}- **${C_NAME}** — ${C_ROLE}\n  - Channel User ID: ${C_ID}\n  - Contact: Available via DM\n"
    done
    # Use awk for safe multi-line replacement
    awk -v block="$(printf '%b' "$CONTACT_BLOCK")" \
        '{gsub(/<!-- ATLAS_SUPPORT_CONTACTS -->/, block)}1' \
        "$ATLAS_BRAIN" > "${ATLAS_BRAIN}.tmp" && mv "${ATLAS_BRAIN}.tmp" "$ATLAS_BRAIN"
    echo "  ✓ Rendered $CONTACT_COUNT support contact(s) into atlas.md"
fi

# Render contacts into AGENTS.md user directory (<!-- ATLAS_SUPPORT_ROWS --> marker)
AGENTS_MD="$WORKSPACE/AGENTS.md"
if [ -f "$AGENTS_MD" ] && grep -q '<!-- ATLAS_SUPPORT_ROWS -->' "$AGENTS_MD"; then
    TABLE_ROWS=""
    CONTACT_COUNT=$(echo "$CONTACTS_JSON" | jq 'length')
    for cidx in $(seq 0 $((CONTACT_COUNT - 1))); do
        C_NAME=$(echo "$CONTACTS_JSON" | jq -r ".[$cidx].name")
        C_ID=$(echo "$CONTACTS_JSON" | jq -r ".[$cidx].channel_id")
        C_ROLE=$(echo "$CONTACTS_JSON" | jq -r ".[$cidx].role // \"Support\"")
        TABLE_ROWS="${TABLE_ROWS}| ${C_NAME} | Atlas Team (${C_ROLE}) | ${C_ID} | T3 | Technical support and maintenance |\n"
    done
    awk -v rows="$(printf '%b' "$TABLE_ROWS")" \
        '{gsub(/<!-- ATLAS_SUPPORT_ROWS -->/, rows)}1' \
        "$AGENTS_MD" > "${AGENTS_MD}.tmp" && mv "${AGENTS_MD}.tmp" "$AGENTS_MD"
    echo "  ✓ Rendered $CONTACT_COUNT support row(s) into AGENTS.md user directory"
fi

# ── Special handling: TEAM_CONTEXT (multi-line safe) ──
# The Phase 1 sed loop can't handle multi-line values safely.
# TEAM_CONTEXT is free text from the client describing their team.
TEAM_CONTEXT=$(jq -r '.TEAM_CONTEXT // ""' "$INTAKE_FILE")
if [ -n "$TEAM_CONTEXT" ]; then
    for tf in "$WORKSPACE"/brain/knowledge/team.md "$WORKSPACE"/brain/knowledge/TEAM.md; do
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
# Phase 1d: EA Conditional Block Processing
# ──────────────────────────────────────
# Templates use <!-- IF_EA -->...<!-- END_IF_EA --> and <!-- IF_NO_EA -->...<!-- END_IF_NO_EA -->
# markers to support deployments with or without a human EA.
# If EA_NAME is empty: strip IF_EA blocks entirely, unwrap IF_NO_EA markers (keep content).
# If EA_NAME is present: strip IF_NO_EA blocks entirely, unwrap IF_EA markers (keep content).
echo ""
echo "▸ Phase 1d: Processing EA conditional blocks..."

EA_NAME_CHECK=$(jq -r '.EA_NAME // ""' "$INTAKE_FILE")
EA_PROCESSED=0

# Collect all files that might contain conditional markers
EA_TARGET_FILES=()
for f in "$WORKSPACE"/skills/*/SKILL.md "$WORKSPACE"/*.md; do
    [ -f "$f" ] || continue
    if grep -q '<!-- IF_EA -->\|<!-- IF_NO_EA -->' "$f" 2>/dev/null; then
        EA_TARGET_FILES+=("$f")
    fi
done

if [ ${#EA_TARGET_FILES[@]} -eq 0 ]; then
    echo "  · No conditional EA markers found, skipping"
else
    if [ -z "$EA_NAME_CHECK" ]; then
        echo "  No EA configured — stripping IF_EA blocks, keeping IF_NO_EA content"
        for f in "${EA_TARGET_FILES[@]}"; do
            # Strip IF_EA blocks (remove markers + content between them)
            perl -0777 -pi -e 's/<!-- IF_EA -->.*?<!-- END_IF_EA -->\n?//gs' "$f"
            # Unwrap IF_NO_EA markers (keep the content inside)
            perl -0777 -pi -e 's/<!-- IF_NO_EA -->\n?//g; s/<!-- END_IF_NO_EA -->\n?//g' "$f"
            EA_PROCESSED=$((EA_PROCESSED + 1))
        done
    else
        echo "  EA configured ($EA_NAME_CHECK) — stripping IF_NO_EA blocks, keeping IF_EA content"
        for f in "${EA_TARGET_FILES[@]}"; do
            # Strip IF_NO_EA blocks (remove markers + content between them)
            perl -0777 -pi -e 's/<!-- IF_NO_EA -->.*?<!-- END_IF_NO_EA -->\n?//gs' "$f"
            # Unwrap IF_EA markers (keep the content inside)
            perl -0777 -pi -e 's/<!-- IF_EA -->\n?//g; s/<!-- END_IF_EA -->\n?//g' "$f"
            EA_PROCESSED=$((EA_PROCESSED + 1))
        done
    fi
    echo "  ✓ Processed $EA_PROCESSED files"
fi

# ──────────────────────────────────────
# Phase 2: Generate register-crons.sh
# ──────────────────────────────────────
# Reads cron-manifest.json (central source of truth for all skill schedules)
# + intake values, generates an executable script of `openclaw cron add` commands.
# Cron payloads are thin: just trigger the skill via SKILL.md — workflow logic
# lives in the skill file, not the cron payload.
echo ""
echo "▸ Phase 2: Generating cron registration script..."

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"
CRON_MANIFEST="$PACKAGE_DIR/core/cron/cron-manifest.json"

if [ ! -f "$CRON_MANIFEST" ]; then
    echo "  ✗ ERROR: cron-manifest.json not found at $CRON_MANIFEST"
    exit 1
fi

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

# Google OAuth scope awareness: auto-disable skills that require ungranted scopes
# inbox-triage requires gmail.modify — if scopes are present but gmail.modify isn't, disable it
GOOGLE_SCOPES=$(jq -c '.GOOGLE_OAUTH_SCOPES // []' "$INTAKE_FILE")
HAS_GMAIL_MODIFY=$(echo "$GOOGLE_SCOPES" | jq 'map(select(test("gmail.modify"))) | length > 0')
SKILL_INBOX_FROM_INTAKE=$(jq -r '.SKILL_INBOX_TRIAGE // ""' "$INTAKE_FILE")

if [ "$GOOGLE_SCOPES" != "[]" ] && [ "$HAS_GMAIL_MODIFY" = "false" ]; then
    # Client connected Google but didn't grant gmail.modify — force-disable inbox-triage
    if [ "$SKILL_INBOX_FROM_INTAKE" != "false" ]; then
        echo "  ⚠ gmail.modify scope not granted — inbox-triage will be disabled"
        echo "    (inbox-triage requires label management permissions)"
    fi
    # Create a temp intake override file with SKILL_INBOX_TRIAGE=false
    INTAKE_FILE_ORIG="$INTAKE_FILE"
    INTAKE_FILE="$(mktemp)"
    jq '.SKILL_INBOX_TRIAGE = false' "$INTAKE_FILE_ORIG" > "$INTAKE_FILE"
    INTAKE_TEMP_OVERRIDE=true
fi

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
TRIAGE_AM_TIME=$(jq -r '.TRIAGE_AM_LOCAL_TIME // "08:00"' "$INTAKE_FILE")
TRIAGE_PM_TIME=$(jq -r '.TRIAGE_PM_LOCAL_TIME // "13:00"' "$INTAKE_FILE")
PREP_TIME=$(jq -r '.MEETING_PREP_LOCAL_TIME // "15:00"' "$INTAKE_FILE")
DEBRIEF_START=$(jq -r '.MEETING_DEBRIEF_START // "07:00"' "$INTAKE_FILE")
DEBRIEF_END=$(jq -r '.MEETING_DEBRIEF_END // "17:00"' "$INTAKE_FILE")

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

# Helper: resolve time override from intake for a given manifest key
get_time_override() {
    local key="$1"
    case "$key" in
        SOD_LOCAL_TIME)            echo "$SOD_TIME" ;;
        EOD_LOCAL_TIME)            echo "$EOD_TIME" ;;
        TRIAGE_AM_LOCAL_TIME)      echo "$TRIAGE_AM_TIME" ;;
        TRIAGE_PM_LOCAL_TIME)      echo "$TRIAGE_PM_TIME" ;;
        MEETING_PREP_LOCAL_TIME)   echo "$PREP_TIME" ;;
        MEETING_DEBRIEF_RANGE)     echo "${DEBRIEF_START}-${DEBRIEF_END}" ;;
        *)                         echo "" ;;
    esac
}

# Helper: apply time override to a cron expression
apply_time_override() {
    local cron_expr="$1"
    local override_key="$2"

    [ -z "$override_key" ] && echo "$cron_expr" && return

    local override_val
    override_val=$(get_time_override "$override_key")
    [ -z "$override_val" ] && echo "$cron_expr" && return

    # Special case: meeting-debrief uses a range (START-END)
    if [ "$override_key" = "MEETING_DEBRIEF_RANGE" ]; then
        local sh eh interval cron_tail
        sh=$(parse_hour "${override_val%%-*}")
        eh=$(parse_hour "${override_val##*-}")
        interval=$(echo "$cron_expr" | awk '{print $1}')
        cron_tail=$(echo "$cron_expr" | awk '{print $3, $4, $5}')
        echo "$interval $sh-$eh $cron_tail"
        return
    fi

    # Standard case: replace hour and minute
    local oh om cron_tail
    oh=$(parse_hour "$override_val")
    om=$(parse_min "$override_val")
    cron_tail=$(echo "$cron_expr" | awk '{print $3, $4, $5}')
    echo "$om $oh $cron_tail"
}

# Helper: resolve delivery target placeholder to actual channel ID
resolve_delivery_target() {
    local placeholder="$1"
    case "$placeholder" in
        "[EXECUTIVE_CHANNEL_ID]")    echo "$DELIVERY_TARGET_ID" ;;
        "[ATLAS_SLACK_CHANNEL_ID]")  echo "$ATLAS_SLACK_CH" ;;
        *)                           echo "$placeholder" ;;
    esac
}

CRON_OUT="$WORKSPACE/register-crons.sh"
ENABLED_COUNT=0
DISABLED_COUNT=0

# Write script preamble
cat > "$CRON_OUT" << 'PREAMBLE'
#!/usr/bin/env bash
# register-crons.sh — Generated by atlas-ea-agent generate-config.sh
# Source of truth: core/cron/cron-manifest.json
# Run inside the OpenClaw container to register all cron jobs.
# Re-running is safe: clears existing jobs first, then re-registers.
set -euo pipefail

echo "Clearing existing cron jobs..."
EXISTING=$(openclaw cron list --json 2>/dev/null || echo '{"jobs":[]}')
for JOB_ID in $(echo "$EXISTING" | node -e "let d='';process.stdin.on('data',c=>d+=c);process.stdin.on('end',()=>{try{const j=JSON.parse(d);(j.jobs||j||[]).forEach(x=>console.log(x.id))}catch(e){}})" 2>/dev/null); do
    openclaw cron remove "$JOB_ID" 2>/dev/null && echo "  Removed: $JOB_ID" || true
done

echo ""
echo "Registering cron jobs..."
PREAMBLE

# Append generated timestamp
printf '\n# Generated: %s\n# Source: core/cron/cron-manifest.json\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$CRON_OUT"

# ── Helper function: emit a single openclaw cron add command ──
# Called for each job (single-job skills call once, multi-job skills call per sub-job).
# Arguments: job_name, job_cron, skill_name, session, light_context,
#            delivery_placeholder, delivery_mode, payload_kind, resolved_target,
#            timeout_sec, skill_model, [job_suffix]
emit_cron_cmd() {
    local job_name="$1" job_cron="$2" skill_name="$3" session="$4"
    local light_context="$5" delivery_placeholder="$6" delivery_mode="$7"
    local payload_kind="$8" resolved_target="$9" timeout_sec="${10}"
    local skill_model="${11}" job_suffix="${12:-}"

    printf '\necho "  → %s"\n' "$job_name"
    printf 'openclaw cron add \\\n'
    printf '  --name "%s" \\\n' "$job_name"
    printf '  --cron "%s" \\\n' "$job_cron"
    printf '  --tz "%s" \\\n' "$CLIENT_TZ"
    printf '  --session %s' "$session"

    # lightContext: strip bootstrap files, use SKILL.md as primary context
    if [ "$light_context" = "true" ]; then
        printf ' \\\n  --light-context'
    fi

    # Thin cron payload: just point to SKILL.md — all workflow logic lives there
    if [ "$delivery_placeholder" = "[ATLAS_SLACK_CHANNEL_ID]" ] && [ -n "$resolved_target" ] && [ "$payload_kind" = "agentTurn" ]; then
        # Atlas ops skills: read SKILL.md + post to Atlas channel
        printf ' \\\n  --message "Read skills/%s/SKILL.md and execute.' "$skill_name"
        [ -n "$job_suffix" ] && printf ' Run: %s.' "$job_suffix"
        printf ' Post your report using the message tool (action=send, channel=slack, target=%s)."' "$resolved_target"
    elif [ "$payload_kind" = "systemEvent" ] && [ "$delivery_mode" = "relay" ]; then
        # Main session relay: inject into executive's DM session via sessions_send
        printf ' \\\n  --system-event "Use sessions_send to send the following message to the DM session (session key: %s): '"'"'Read skills/%s/SKILL.md and execute.' "$DM_SESSION_KEY" "$skill_name"
        [ -n "$job_suffix" ] && printf ' Run: %s.' "$job_suffix"
        printf ' Post the output using the message tool (action=send, channel=%s, target=%s). After posting, reply NO_REPLY.'"'"' Then reply NO_REPLY yourself."' "$PRIMARY_CHANNEL" "$DELIVERY_TARGET_ID"
    elif [ "$payload_kind" = "agentTurn" ]; then
        # Isolated agentTurn: just read and execute
        printf ' \\\n  --message "Read skills/%s/SKILL.md and execute.' "$skill_name"
        [ -n "$job_suffix" ] && printf ' Run: %s.' "$job_suffix"
        printf '"'
    fi

    # Timeout
    if [ -n "$timeout_sec" ] && [ "$timeout_sec" != "null" ]; then
        printf ' \\\n  --timeout-seconds %s' "$timeout_sec"
    fi

    # No-deliver for isolated sessions that handle their own delivery or atlas-targeted
    if [ "$session" = "isolated" ] && { [ "$delivery_mode" = "none" ] || [ "$delivery_placeholder" = "[ATLAS_SLACK_CHANNEL_ID]" ]; }; then
        printf ' \\\n  --no-deliver'
    fi

    # Model
    if [ -n "$skill_model" ] && [ "$skill_model" != "null" ]; then
        printf ' \\\n  --model "%s"' "$skill_model"
    fi

    printf '\n'
}

# ── Process cron-manifest.json ──
MANIFEST_LEN=$(jq 'length' "$CRON_MANIFEST")

for idx in $(seq 0 $((MANIFEST_LEN - 1))); do
    SKILL_NAME=$(jq -r ".[$idx].skill" "$CRON_MANIFEST")
    JOB_NAME=$(jq -r ".[$idx].name" "$CRON_MANIFEST")
    SKILL_SESSION=$(jq -r ".[$idx].session" "$CRON_MANIFEST")
    LIGHT_CONTEXT=$(jq -r ".[$idx].lightContext" "$CRON_MANIFEST")
    DELIVERY_PLACEHOLDER=$(jq -r ".[$idx].delivery_target" "$CRON_MANIFEST")
    DELIVERY_MODE=$(jq -r ".[$idx].delivery_mode" "$CRON_MANIFEST")
    PAYLOAD_KIND=$(jq -r ".[$idx].payload_kind" "$CRON_MANIFEST")
    MODEL_TIER=$(jq -r ".[$idx].model_tier" "$CRON_MANIFEST")
    TIMEOUT_SEC=$(jq -r ".[$idx].timeout_seconds // empty" "$CRON_MANIFEST")
    ENABLED_DEFAULT=$(jq -r ".[$idx].enabled_by_default" "$CRON_MANIFEST")
    INTAKE_FLAG=$(jq -r ".[$idx].intake_flag // empty" "$CRON_MANIFEST")
    HAS_JOBS=$(jq ".[$idx] | has(\"jobs\")" "$CRON_MANIFEST")

    # Resolve model tier to actual model ID
    case "$MODEL_TIER" in
        premium)  SKILL_MODEL="$PRIMARY_MODEL" ;;
        standard) SKILL_MODEL="$BACKGROUND_MODEL" ;;
        *)        SKILL_MODEL="" ;;
    esac

    # Resolve delivery target placeholder to actual channel ID
    RESOLVED_TARGET=$(resolve_delivery_target "$DELIVERY_PLACEHOLDER")

    # Check if skill is enabled: intake flag overrides, else use enabled_by_default
    ENABLED="$ENABLED_DEFAULT"
    if [ -n "$INTAKE_FLAG" ]; then
        INTAKE_ENABLED=$(jq -r --arg flag "$INTAKE_FLAG" 'if has($flag) then .[$flag] else empty end' "$INTAKE_FILE")
        [ -n "$INTAKE_ENABLED" ] && ENABLED="$INTAKE_ENABLED"
    fi

    if [ "$ENABLED" != "true" ]; then
        DISABLED_COUNT=$((DISABLED_COUNT + 1))
        echo "  · Skipped $SKILL_NAME (disabled)"
        continue
    fi

    # Skip atlas-targeted skills if no Atlas Slack channel is configured
    if [ "$DELIVERY_PLACEHOLDER" = "[ATLAS_SLACK_CHANNEL_ID]" ] && [ -z "$ATLAS_SLACK_CH" ]; then
        DISABLED_COUNT=$((DISABLED_COUNT + 1))
        echo "  · Skipped $SKILL_NAME (no ATLAS_SLACK_CHANNEL_ID in intake)"
        continue
    fi

    # ── Multi-job skills (e.g., inbox-triage AM/PM) ──
    if [ "$HAS_JOBS" = "true" ]; then
        JOB_COUNT=$(jq ".[$idx].jobs | length" "$CRON_MANIFEST")
        for j in $(seq 0 $((JOB_COUNT - 1))); do
            SUB_NAME=$(jq -r ".[$idx].jobs[$j].name" "$CRON_MANIFEST")
            SUB_CRON=$(jq -r ".[$idx].jobs[$j].schedule" "$CRON_MANIFEST")
            SUB_SUFFIX=$(jq -r ".[$idx].jobs[$j].suffix" "$CRON_MANIFEST")
            SUB_TIME_KEY=$(jq -r ".[$idx].jobs[$j].time_override_key // empty" "$CRON_MANIFEST")

            # Apply time override if present
            if [ -n "$SUB_TIME_KEY" ]; then
                SUB_CRON=$(apply_time_override "$SUB_CRON" "$SUB_TIME_KEY")
            fi

            emit_cron_cmd "$SUB_NAME" "$SUB_CRON" "$SKILL_NAME" "$SKILL_SESSION" \
                "$LIGHT_CONTEXT" "$DELIVERY_PLACEHOLDER" "$DELIVERY_MODE" \
                "$PAYLOAD_KIND" "$RESOLVED_TARGET" "$TIMEOUT_SEC" \
                "$SKILL_MODEL" "$SUB_SUFFIX" >> "$CRON_OUT"
            ENABLED_COUNT=$((ENABLED_COUNT + 1))
        done
    else
        # ── Single-job skill ──
        JOB_CRON=$(jq -r ".[$idx].schedule" "$CRON_MANIFEST")
        TIME_KEY=$(jq -r ".[$idx].time_override_key // empty" "$CRON_MANIFEST")

        # Apply time override if present
        if [ -n "$TIME_KEY" ]; then
            JOB_CRON=$(apply_time_override "$JOB_CRON" "$TIME_KEY")
        fi

        emit_cron_cmd "$JOB_NAME" "$JOB_CRON" "$SKILL_NAME" "$SKILL_SESSION" \
            "$LIGHT_CONTEXT" "$DELIVERY_PLACEHOLDER" "$DELIVERY_MODE" \
            "$PAYLOAD_KIND" "$RESOLVED_TARGET" "$TIMEOUT_SEC" \
            "$SKILL_MODEL" >> "$CRON_OUT"
        ENABLED_COUNT=$((ENABLED_COUNT + 1))
    fi

    echo "  ✓ $SKILL_NAME"
done

# ── Infrastructure jobs (not in cron-manifest — hardcoded) ──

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

# Clean up temp intake override file if created (scope-awareness)
if [ "${INTAKE_TEMP_OVERRIDE:-false}" = "true" ] && [ -f "$INTAKE_FILE" ]; then
    rm -f "$INTAKE_FILE"
fi
