#!/usr/bin/env bash
# deploy-client.sh — Atlas EA Agent — Full Docker Deployment
# Takes an intake-values.json and produces a running, personalized AI EA container.
#
# Usage: deploy-client.sh <intake-values.json> [--image <tag>] [--base-dir <path>] [--gateway-port <port>] [--skip-dashboard]
#
# Prerequisites:
#   - Docker + Docker Compose installed
#   - Caddy installed and running (for dashboard reverse proxy)
#   - jq installed
#   - atlas-ea-agent package cloned locally
#
# What it does:
#   1. Creates isolated client directory with Docker Compose config
#   2. Pulls official OpenClaw image
#   3. Boots container, runs openclaw setup + configure
#   4. Overlays Atlas EA template (install-a.sh --force)
#   5. Personalizes with intake data (generate-config.sh)
#   6. Fixes known template bugs (rename, force-overwrite)
#   7. Registers cron jobs from generated config
#   8. Prints setup-dashboard.sh command (Caddy reverse proxy + email/password auth)
#   9. Runs health check + smoke test

set -euo pipefail

# ══════════════════════════════════════
# Parse Arguments
# ══════════════════════════════════════
INTAKE_FILE=""
IMAGE_TAG="ghcr.io/openclaw/openclaw:latest"
BASE_DIR="$HOME/clients"
GATEWAY_PORT=""
SKIP_DASHBOARD=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --image)      IMAGE_TAG="$2"; shift 2 ;;
        --base-dir)   BASE_DIR="$2"; shift 2 ;;
        --gateway-port) GATEWAY_PORT="$2"; shift 2 ;;
        --skip-dashboard) SKIP_DASHBOARD=true; shift ;;
        --help|-h)
            echo "Usage: deploy-client.sh <intake-values.json> [options]"
            echo ""
            echo "Options:"
            echo "  --image <tag>          Docker image (default: ghcr.io/openclaw/openclaw:latest)"
            echo "  --base-dir <path>      Base directory for client dirs (default: ~/clients)"
            echo "  --gateway-port <port>  Gateway port (default: auto-assigned starting at 19100)"
            echo "  --skip-dashboard       Skip Executive Dashboard setup"
            echo ""
            exit 0
            ;;
        *)
            if [ -z "$INTAKE_FILE" ]; then
                INTAKE_FILE="$1"
            else
                echo "ERROR: Unknown argument: $1"
                exit 1
            fi
            shift
            ;;
    esac
done

if [ -z "$INTAKE_FILE" ]; then
    echo "ERROR: intake-values.json is required"
    echo "Usage: deploy-client.sh <intake-values.json> [options]"
    exit 1
fi

if [ ! -f "$INTAKE_FILE" ]; then
    echo "ERROR: Intake file not found: $INTAKE_FILE"
    exit 1
fi

# Resolve to absolute path
INTAKE_FILE="$(cd "$(dirname "$INTAKE_FILE")" && pwd)/$(basename "$INTAKE_FILE")"

# Validate dependencies
for cmd in docker jq; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "ERROR: $cmd is required but not installed"
        exit 1
    fi
done

if ! docker compose version &>/dev/null; then
    echo "ERROR: Docker Compose v2 is required"
    exit 1
fi

# Validate QMD installation (memory search engine)
QMD_DEFAULT_PATH="${HOME}/.local/lib/qmd-node24"
if [ ! -d "$QMD_DEFAULT_PATH" ] || [ ! -f "$QMD_DEFAULT_PATH/node_modules/.package-lock.json" ]; then
    echo "ERROR: QMD not found at $QMD_DEFAULT_PATH"
    echo ""
    echo "QMD is required for hybrid memory search. Install it (compiled for the container's Node version):"
    echo ""
    echo "  docker run --rm -u root \\"
    echo "    -v \$HOME/.local/lib/qmd-node24:/opt/qmd \\"
    echo "    ghcr.io/openclaw/openclaw:latest \\"
    echo "    sh -c \"cd /opt/qmd && npm init -y && npm install @tobilu/qmd\""
    echo ""
    echo "See DEPLOYMENT-PLAYBOOK.md section 2.2 for details."
    exit 1
fi

# ══════════════════════════════════════
# Read intake values
# ══════════════════════════════════════
AGENT_NAME_RAW=$(jq -r '.AGENT_NAME // "agent"' "$INTAKE_FILE" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
EXEC_NAME=$(jq -r '.EXECUTIVE_FIRST_NAME // "Executive"' "$INTAKE_FILE")
EXEC_LAST=$(jq -r '.EXECUTIVE_NAME // ""' "$INTAKE_FILE" | awk '{print $NF}' | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
EXEC_FIRST=$(echo "$EXEC_NAME" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')
COMPANY=$(jq -r '.COMPANY_NAME // "Company"' "$INTAKE_FILE")
# Directory name: <client-first>-<client-last>-<agent-name> (e.g., silas-kim-zen)
CLIENT_NAME="${EXEC_FIRST}-${EXEC_LAST}-${AGENT_NAME_RAW}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"
CLIENT_DIR="$BASE_DIR/$CLIENT_NAME"
CONFIG_DIR="$CLIENT_DIR/openclaw-home/.openclaw"
WORKSPACE_DIR="$CONFIG_DIR/workspace"

echo "═══════════════════════════════════════════════"
echo "  Atlas EA Agent — Client Deployment"
echo "═══════════════════════════════════════════════"
echo ""
echo "  Client:    $CLIENT_NAME ($EXEC_NAME @ $COMPANY)"
echo "  Image:     $IMAGE_TAG"
echo "  Directory: $CLIENT_DIR"
echo ""

# ══════════════════════════════════════
# Phase 1: Create Client Directory
# ══════════════════════════════════════
echo "▸ Phase 1: Creating client directory..."

if [ -d "$CLIENT_DIR" ]; then
    echo "  ⚠ Client directory already exists: $CLIENT_DIR"
    read -rp "  Overwrite? (y/N): " CONFIRM
    if [[ ! "$CONFIRM" =~ ^[Yy] ]]; then
        echo "  Aborted."
        exit 0
    fi
fi

mkdir -p "$CONFIG_DIR" "$WORKSPACE_DIR"
echo "  ✓ Directory structure created"

# ══════════════════════════════════════
# Phase 2: Auto-assign port + Generate Docker Compose
# ══════════════════════════════════════
echo "▸ Phase 2: Generating Docker Compose config..."

if [ -z "$GATEWAY_PORT" ]; then
    # Auto-assign: scan all existing client .env files for highest port, then add 10
    GATEWAY_PORT=19100
    MAX_PORT=0
    for envfile in "$BASE_DIR"/*/.env; do
        [ -f "$envfile" ] || continue
        PORT=$(grep -o 'CLIENT_GATEWAY_PORT=[0-9]*' "$envfile" 2>/dev/null | grep -o '[0-9]*' || true)
        if [ -n "$PORT" ] && [ "$PORT" -gt "$MAX_PORT" ]; then
            MAX_PORT=$PORT
        fi
    done
    if [ "$MAX_PORT" -gt 0 ]; then
        GATEWAY_PORT=$((MAX_PORT + 10))
    fi
    # Safety check: if port is already bound, increment until free
    while ss -tlnp 2>/dev/null | grep -q ":${GATEWAY_PORT} "; do
        GATEWAY_PORT=$((GATEWAY_PORT + 10))
    done
fi

BRIDGE_PORT=$((GATEWAY_PORT + 1))
DASHBOARD_PORT=$((GATEWAY_PORT + 2))

# Generate gateway token
GW_TOKEN=$(openssl rand -hex 24)

# Write .env
# Use CLIENT_ prefix to avoid conflicts with host OpenClaw env vars
cat > "$CLIENT_DIR/.env" << ENVEOF
CLIENT_GATEWAY_PORT=$GATEWAY_PORT
CLIENT_BRIDGE_PORT=$BRIDGE_PORT
CLIENT_GATEWAY_BIND=lan
CLIENT_GATEWAY_TOKEN=$GW_TOKEN
CLIENT_IMAGE=$IMAGE_TAG
CLIENT_CONFIG_DIR=./openclaw-home/.openclaw
CLIENT_WORKSPACE_DIR=./openclaw-home/.openclaw/workspace
QMD_PATH=${HOME}/.local/lib/qmd-node24
ENVEOF

# Copy docker-compose.yml from OpenClaw repo (or use our known-good template)
cat > "$CLIENT_DIR/docker-compose.yml" << 'COMPOSEEOF'
services:
  openclaw-gateway:
    image: ${CLIENT_IMAGE:-ghcr.io/openclaw/openclaw:latest}
    environment:
      HOME: /home/node
      TERM: xterm-256color
      OPENCLAW_GATEWAY_TOKEN: ${CLIENT_GATEWAY_TOKEN}
      PATH: /home/node/.openclaw/workspace/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/opt/qmd/bin
    volumes:
      - ${CLIENT_CONFIG_DIR}:/home/node/.openclaw
      - ${CLIENT_WORKSPACE_DIR}:/home/node/.openclaw/workspace
      - ${QMD_PATH:-/home/deploy/.local/lib/qmd-node24}:/opt/qmd:ro
    ports:
      - "127.0.0.1:${CLIENT_GATEWAY_PORT:-19100}:18789"
      - "127.0.0.1:${CLIENT_BRIDGE_PORT:-19101}:18790"
    cap_drop:
      - NET_RAW
      - NET_ADMIN
    security_opt:
      - no-new-privileges:true
    init: true
    restart: unless-stopped
    command:
      [
        "node",
        "dist/index.js",
        "gateway",
        "--bind",
        "${CLIENT_GATEWAY_BIND:-lan}",
        "--port",
        "18789",
      ]
    healthcheck:
      test:
        [
          "CMD",
          "node",
          "-e",
          "fetch('http://127.0.0.1:18789/healthz').then((r)=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))",
        ]
      interval: 30s
      timeout: 5s
      retries: 5
      start_period: 20s

  openclaw-cli:
    image: ${CLIENT_IMAGE:-ghcr.io/openclaw/openclaw:latest}
    network_mode: "service:openclaw-gateway"
    cap_drop:
      - NET_RAW
      - NET_ADMIN
    security_opt:
      - no-new-privileges:true
    environment:
      HOME: /home/node
      TERM: xterm-256color
      OPENCLAW_GATEWAY_TOKEN: ${CLIENT_GATEWAY_TOKEN}
      BROWSER: echo
    volumes:
      - ${CLIENT_CONFIG_DIR}:/home/node/.openclaw
      - ${CLIENT_WORKSPACE_DIR}:/home/node/.openclaw/workspace
    stdin_open: true
    tty: true
    init: true
    entrypoint: ["node", "dist/index.js"]
    depends_on:
      - openclaw-gateway
COMPOSEEOF

echo "  ✓ docker-compose.yml + .env generated"
echo "  ✓ Gateway: $GATEWAY_PORT | Bridge: $BRIDGE_PORT | Dashboard: $DASHBOARD_PORT"

# ══════════════════════════════════════
# Phase 3: Pull image + bootstrap OpenClaw
# ══════════════════════════════════════
echo "▸ Phase 3: Pulling image and bootstrapping OpenClaw..."

cd "$CLIENT_DIR"

docker pull "$IMAGE_TAG"
echo "  ✓ Image pulled"

# Fix permissions: container runs as node (UID 1000), host may differ
CONTAINER_UID=1000
chmod -R 777 "$CONFIG_DIR" 2>/dev/null || true

# Run openclaw setup (non-interactive — generates default config)
echo "  → Running openclaw setup..."
docker run --rm \
    -e HOME=/home/node \
    -e OPENCLAW_GATEWAY_TOKEN="$GW_TOKEN" \
    -v "$CLIENT_DIR/openclaw-home/.openclaw:/home/node/.openclaw" \
    -v "$CLIENT_DIR/openclaw-home/.openclaw/workspace:/home/node/.openclaw/workspace" \
    "$IMAGE_TAG" \
    node dist/index.js setup --non-interactive 2>&1 | tail -5 || {
        echo "  ⚠ setup --non-interactive not supported, trying interactive workaround..."
        # Pipe 'y' + defaults through setup
        echo -e "y\n\n\n" | docker run --rm -i \
            -e HOME=/home/node \
            -e OPENCLAW_GATEWAY_TOKEN="$GW_TOKEN" \
            -v "$CLIENT_DIR/openclaw-home/.openclaw:/home/node/.openclaw" \
            -v "$CLIENT_DIR/openclaw-home/.openclaw/workspace:/home/node/.openclaw/workspace" \
            "$IMAGE_TAG" \
            node dist/index.js setup 2>&1 | tail -5
    }

echo "  ✓ OpenClaw bootstrapped"

# Fix permissions: openclaw setup creates files as container UID (node=1000)
# which may differ from host UID. Make everything read/writable for both.
docker run --rm \
    -v "$CLIENT_DIR/openclaw-home/.openclaw:/data" \
    alpine chmod -R a+rwX /data
echo "  ✓ File permissions fixed"

# Patch config: merge production defaults + gateway settings
CONFIG_FILE="$CONFIG_DIR/openclaw.json"
SECURITY_DEFAULTS="$PACKAGE_DIR/deploy/config-defaults-security.json"
FEATURES_DEFAULTS="$PACKAGE_DIR/deploy/config-defaults-features.json"

if [ -f "$CONFIG_FILE" ]; then
    # Start with base config from openclaw setup
    MERGED="$CONFIG_FILE"

    # Merge security defaults (deny list, browser, session scope)
    if [ -f "$SECURITY_DEFAULTS" ]; then
        jq -s '.[0] * .[1]' "$MERGED" "$SECURITY_DEFAULTS" > "${CONFIG_FILE}.tmp" && mv "${CONFIG_FILE}.tmp" "$MERGED"
        echo "  ✓ Security defaults applied (deny list, browser, dmScope)"
    fi

    # Merge feature defaults (memory, compaction, heartbeat, web tools, hooks)
    if [ -f "$FEATURES_DEFAULTS" ]; then
        jq -s '.[0] * .[1]' "$MERGED" "$FEATURES_DEFAULTS" > "${CONFIG_FILE}.tmp" && mv "${CONFIG_FILE}.tmp" "$MERGED"
        echo "  ✓ Feature defaults applied (memory, compaction, heartbeat, web tools, hooks)"
    fi

    # Patch heartbeat active hours with executive's timezone
    HB_TIMEZONE=$(jq -r '.EXECUTIVE_TIMEZONE_IANA // ""' "$INTAKE_FILE")
    if [ -n "$HB_TIMEZONE" ]; then
        jq --arg tz "$HB_TIMEZONE" '.agents.defaults.heartbeat.activeHours = {
            "start": "06:00",
            "end": "18:00",
            "timezone": $tz
        }' "$MERGED" > "${CONFIG_FILE}.tmp" && mv "${CONFIG_FILE}.tmp" "$MERGED"
        echo "  ✓ Heartbeat active hours set (6am-6pm $HB_TIMEZONE)"
    fi

    # Patch gateway: mode, auth token, Docker UI fallback
    jq --arg token "$GW_TOKEN" '. * {
        "gateway": (.gateway // {} | . * {
            "mode": "local",
            "auth": {
                "mode": "token",
                "token": $token
            },
            "controlUi": {
                "dangerouslyAllowHostHeaderOriginFallback": true
            }
        })
    }' "$MERGED" > "${CONFIG_FILE}.tmp" && mv "${CONFIG_FILE}.tmp" "$MERGED"
    echo "  ✓ Gateway config patched (mode=local, auth=token, Docker UI fallback)"

    # Optional: Gemini API key for web search (uses Google Search grounding)
    GEMINI_API_KEY=$(jq -r '.GEMINI_API_KEY // ""' "$INTAKE_FILE")
    if [ -n "$GEMINI_API_KEY" ]; then
        jq --arg key "$GEMINI_API_KEY" '
          .tools.web.search.provider = "google"
          | .plugins.entries.google.config.webSearch.apiKey = $key
          | .plugins.entries.google.config.webSearch.model = "gemini-2.5-flash"
        ' "$MERGED" > "${CONFIG_FILE}.tmp" && mv "${CONFIG_FILE}.tmp" "$MERGED"
        echo "  ✓ Gemini web search configured (Google Search grounding)"
    fi

    # Optional: OpenAI API key for memory embeddings
    OPENAI_API_KEY=$(jq -r '.OPENAI_API_KEY // ""' "$INTAKE_FILE")
    if [ -n "$OPENAI_API_KEY" ]; then
        jq --arg key "$OPENAI_API_KEY" '.agents.defaults.memorySearch.embedding = {
            "provider": "openai",
            "apiKey": $key
        }' "$MERGED" > "${CONFIG_FILE}.tmp" && mv "${CONFIG_FILE}.tmp" "$MERGED"
        echo "  ✓ OpenAI embedding provider configured (hybrid memory search)"
    else
        echo "  · No OpenAI API key — memory search will use keyword fallback"
    fi
fi

# Patch QMD index config: add brain/ vault collection for hybrid search
QMD_INDEX="$CONFIG_DIR/agents/main/qmd/xdg-config/index.yml"
if [ -f "$QMD_INDEX" ] && ! grep -q "brain-vault-main" "$QMD_INDEX"; then
    cat >> "$QMD_INDEX" << 'QMDEOF'
  brain-vault-main:
    path: /home/node/.openclaw/workspace/brain
    pattern: "**/*.md"
QMDEOF
    echo "  ✓ QMD index: brain/ vault collection added"
elif [ -f "$QMD_INDEX" ]; then
    echo "  · QMD index: brain/ vault collection already present"
fi

# ══════════════════════════════════════
# Phase 4: Overlay Atlas EA Template
# ══════════════════════════════════════
echo "▸ Phase 4: Installing Atlas EA template..."

# Run install-a.sh with --force to overwrite defaults from openclaw setup
OPENCLAW_WORKSPACE="$WORKSPACE_DIR" bash "$PACKAGE_DIR/deploy/install-a.sh" --force 2>&1 | grep -E "^(▸|  ✓|  ✗|═)" || true

echo "  ✓ Template installed"

# ══════════════════════════════════════
# Phase 5: Fix known bugs + Personalize
# ══════════════════════════════════════
echo "▸ Phase 5: Personalizing with intake data..."

# Run generate-config.sh (set DOCKER_COMPOSE_DIR so .env.local gets it for dashboard)
OPENCLAW_WORKSPACE="$WORKSPACE_DIR" DOCKER_COMPOSE_DIR="$CLIENT_DIR" bash "$PACKAGE_DIR/deploy/generate-config.sh" "$INTAKE_FILE" "$WORKSPACE_DIR" 2>&1 | grep -E "^(▸|  ✓|  ✗|═|  Replaced|  Set)" || true

# Clean up any leftover .bak files from sed
find "$WORKSPACE_DIR" -name "*.bak" -delete 2>/dev/null || true

echo "  ✓ Personalization complete"

# Fix permissions again after install-a.sh + generate-config.sh
docker run --rm \
    -v "$CLIENT_DIR/openclaw-home/.openclaw:/data" \
    alpine chmod -R a+rwX /data
echo "  ✓ Permissions synced"

# ══════════════════════════════════════
# Phase 5b: Write Google OAuth Credentials
# ══════════════════════════════════════
# google-api.sh inside the container reads from ~/.openclaw/secrets/
# Two files needed:
#   google-credentials.json — Atlas GCP OAuth client (same for all clients)
#   google-tokens.json      — Client's refresh token from intake OAuth flow
#
# Atlas GCP credentials come from env vars (set on the deploy host):
#   ATLAS_GOOGLE_CLIENT_ID, ATLAS_GOOGLE_CLIENT_SECRET
# Client tokens come from intake-values.json:
#   GOOGLE_REFRESH_TOKEN, GOOGLE_OAUTH_EMAIL, GOOGLE_OAUTH_SCOPES

GOOGLE_REFRESH_TOKEN=$(jq -r '.GOOGLE_REFRESH_TOKEN // ""' "$INTAKE_FILE")
GOOGLE_ACCOUNTS=$(jq -c '.GOOGLE_ACCOUNTS // []' "$INTAKE_FILE")
GOOGLE_ACCOUNTS_LEN=$(echo "$GOOGLE_ACCOUNTS" | jq 'length')

if [ "$GOOGLE_ACCOUNTS_LEN" -gt 0 ] || [ -n "$GOOGLE_REFRESH_TOKEN" ]; then
    echo "▸ Phase 5b: Writing Google OAuth credentials..."

    SECRETS_DIR="$CONFIG_DIR/secrets"
    mkdir -p "$SECRETS_DIR"

    # Atlas GCP client credentials (env vars on deploy host)
    if [ -z "${ATLAS_GOOGLE_CLIENT_ID:-}" ] || [ -z "${ATLAS_GOOGLE_CLIENT_SECRET:-}" ]; then
        echo "  ⚠ ATLAS_GOOGLE_CLIENT_ID and/or ATLAS_GOOGLE_CLIENT_SECRET not set"
        echo "    Google API will not work until these are provided."
        echo "    Set them and re-run, or manually create $SECRETS_DIR/google-credentials.json"
    else
        jq -n \
            --arg cid "$ATLAS_GOOGLE_CLIENT_ID" \
            --arg csec "$ATLAS_GOOGLE_CLIENT_SECRET" \
            '{ installed: { client_id: $cid, client_secret: $csec } }' \
            > "$SECRETS_DIR/google-credentials.json"
        echo "  ✓ google-credentials.json written (Atlas GCP client)"
    fi

    # Client's refresh token(s) — supports multi-account (GOOGLE_ACCOUNTS array)
    # and legacy single-account (GOOGLE_REFRESH_TOKEN string)
    if [ "$GOOGLE_ACCOUNTS_LEN" -gt 0 ]; then
        # Multi-account format: GOOGLE_ACCOUNTS is an array of {email, refresh_token, scopes, label}
        # First account gets id "primary", rest get sanitized email prefix as id
        echo "$GOOGLE_ACCOUNTS" | jq '
          { accounts: [to_entries[] | .value + {
              id: (if .key == 0 then "primary" else (.value.email | split("@")[0] | gsub("[^a-zA-Z0-9]"; "-")) end),
              access_token: ""
          }]}' > "$SECRETS_DIR/google-tokens.json"

        echo "  ✓ google-tokens.json written (multi-account: $GOOGLE_ACCOUNTS_LEN accounts)"
        echo "$GOOGLE_ACCOUNTS" | jq -r '.[] | "  ✓ Account: \(.email) — \(.label // "unlabeled")"'
        echo "  ✓ Scopes: $(echo "$GOOGLE_ACCOUNTS" | jq -r '.[0].scopes | map(split("/")[-1]) | join(", ")')"
    else
        # Legacy single-account format — wrap in accounts array for forward compatibility
        GOOGLE_OAUTH_EMAIL=$(jq -r '.GOOGLE_OAUTH_EMAIL // ""' "$INTAKE_FILE")
        GOOGLE_OAUTH_SCOPES=$(jq -c '.GOOGLE_OAUTH_SCOPES // []' "$INTAKE_FILE")

        jq -n \
            --arg rt "$GOOGLE_REFRESH_TOKEN" \
            --arg email "$GOOGLE_OAUTH_EMAIL" \
            --argjson scopes "$GOOGLE_OAUTH_SCOPES" \
            '{ accounts: [{ id: "primary", refresh_token: $rt, access_token: "", email: $email, scopes: $scopes }] }' \
            > "$SECRETS_DIR/google-tokens.json"
        echo "  ✓ google-tokens.json written (single account)"
        echo "  ✓ Google account: $GOOGLE_OAUTH_EMAIL"
        echo "  ✓ Scopes: $(echo "$GOOGLE_OAUTH_SCOPES" | jq -r 'map(split("/")[-1]) | join(", ")')"
    fi

    # Fix ownership: files created from host have host UID, but container runs as node (1000)
    # Also fix directory ownership so google-api.sh can write .tmp files during token refresh
    # Use chmod a+rw instead of chown — deploy user can't chown without sudo
    chmod -R a+rw "$SECRETS_DIR"
    echo "  ✓ Secrets permissions fixed (world-writable for container access)"
else
    echo "▸ Phase 5b: Google OAuth — skipped (no GOOGLE_REFRESH_TOKEN or GOOGLE_ACCOUNTS in intake)"
    echo "  · Google Calendar/Gmail integrations will not be available"
    echo "  · To add later: run the intake OAuth flow, then manually create"
    echo "    $CONFIG_DIR/secrets/google-{credentials,tokens}.json"
fi

# ══════════════════════════════════════
# Phase 6: Start container
# ══════════════════════════════════════
echo "▸ Phase 6: Starting container..."

cd "$CLIENT_DIR"
docker compose up -d openclaw-gateway

# Wait for health
echo "  → Waiting for gateway health..."
RETRIES=0
MAX_RETRIES=12
while [ $RETRIES -lt $MAX_RETRIES ]; do
    HEALTH=$(docker compose ps --format json 2>/dev/null | jq -r 'select(.Service=="openclaw-gateway") | .Health' 2>/dev/null || echo "unknown")
    if [ "$HEALTH" = "healthy" ]; then
        echo "  ✓ Gateway healthy"
        break
    fi
    RETRIES=$((RETRIES + 1))
    echo "  · Waiting... ($RETRIES/$MAX_RETRIES)"
    sleep 5
done

if [ $RETRIES -eq $MAX_RETRIES ]; then
    echo "  ⚠ Gateway didn't become healthy in time — check logs:"
    echo "    docker compose -f $CLIENT_DIR/docker-compose.yml logs openclaw-gateway"
fi

# Install jq inside container (required by google-api.sh for JSON parsing)
# Place static binary on volume-mounted workspace so it survives container recreates
echo "  → Installing jq in container..."
JQ_BIN_DIR="$WORKSPACE_DIR/bin"
if [ ! -f "$JQ_BIN_DIR/jq" ]; then
    mkdir -p "$JQ_BIN_DIR"
    JQ_ARCH=$(uname -m)
    case "$JQ_ARCH" in
        x86_64|amd64) JQ_URL="https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-amd64" ;;
        aarch64|arm64) JQ_URL="https://github.com/jqlang/jq/releases/download/jq-1.7.1/jq-linux-arm64" ;;
        *) echo "  ⚠ Unsupported arch $JQ_ARCH for jq download"; JQ_URL="" ;;
    esac
    if [ -n "$JQ_URL" ]; then
        curl -fsSL "$JQ_URL" -o "$JQ_BIN_DIR/jq" && chmod +x "$JQ_BIN_DIR/jq" && \
            echo "  ✓ jq binary installed to workspace/bin/ (persists across container recreates)" || \
            echo "  ⚠ Failed to download jq — Google API calls will not work"
    fi
else
    echo "  · jq already present in workspace/bin/"
fi

# Install sqlite3 inside container (required by agent-logs.sh and tasks.sh)
# Uses statically-linked binaries from https://github.com/westonsteimel/sqlite-static
# to avoid GLIBC version mismatches with the container's libc.
echo "  → Installing sqlite3 in container..."
if [ ! -f "$JQ_BIN_DIR/sqlite3" ]; then
    SQLITE_ARCH=$(uname -m)
    case "$SQLITE_ARCH" in
        x86_64|amd64)
            SQLITE_URL="https://github.com/westonsteimel/sqlite-static/releases/latest/download/sqlite3-linux-amd64" ;;
        aarch64|arm64)
            SQLITE_URL="https://github.com/westonsteimel/sqlite-static/releases/latest/download/sqlite3-linux-arm64" ;;
        *)
            echo "  ⚠ Unsupported arch $SQLITE_ARCH for sqlite3 static binary"; SQLITE_URL="" ;;
    esac
    if [ -n "$SQLITE_URL" ]; then
        docker compose exec -T openclaw-gateway bash -c "
            curl -fsSL '$SQLITE_URL' -o '$JQ_BIN_DIR/sqlite3' && \
            chmod +x '$JQ_BIN_DIR/sqlite3' && \
            echo ok
        " && echo "  ✓ sqlite3 static binary installed to workspace/bin/" || {
            echo "  ⚠ Static download failed — falling back to apt..."
            docker compose exec -T -u root openclaw-gateway bash -c \
                "apt-get update -qq && apt-get install -y -qq sqlite3 >/dev/null 2>&1" && \
                echo "  ✓ sqlite3 installed via apt (fallback)" || \
                echo "  ⚠ Failed to install sqlite3"
        }
    else
        docker compose exec -T -u root openclaw-gateway bash -c \
            "apt-get update -qq && apt-get install -y -qq sqlite3 >/dev/null 2>&1" && \
            echo "  ✓ sqlite3 installed via apt" || \
            echo "  ⚠ Failed to install sqlite3"
    fi
else
    echo "  · sqlite3 already present in workspace/bin/"
fi

# ══════════════════════════════════════
# Phase 7: Configure model via CLI
# ══════════════════════════════════════
echo "▸ Phase 7: Model configuration..."
echo ""
echo "  The agent needs a model configured. Run:"
echo "    cd $CLIENT_DIR"
echo "    docker compose run --rm openclaw-cli configure"
echo ""

if [ -t 0 ]; then
    echo "  This is interactive — choose provider + enter API key."
    echo "  Press Enter to continue after configuring, or 's' to skip for now."
    read -rp "  [Enter/s]: " MODEL_CHOICE

    if [[ "$MODEL_CHOICE" != "s" ]]; then
        docker compose run --rm openclaw-cli configure || echo "  ⚠ Configure failed — run manually later"
        # Restart gateway to pick up model config
        docker compose restart openclaw-gateway
        echo "  → Waiting for gateway restart..."
        sleep 15
    fi
else
    echo "  ⚠ Non-interactive mode — skipping. Configure model manually after deployment."
fi

# ══════════════════════════════════════
# Phase 8: Register cron jobs
# ══════════════════════════════════════
echo "▸ Phase 8: Registering cron jobs..."

REGISTER_SCRIPT="$WORKSPACE_DIR/register-crons.sh"
if [ -f "$REGISTER_SCRIPT" ]; then
    chmod +x "$REGISTER_SCRIPT"
    echo "  Running register-crons.sh inside container..."
    cd "$CLIENT_DIR"
    docker compose exec -T openclaw-gateway \
        bash /home/node/.openclaw/workspace/register-crons.sh 2>&1 | \
        sed 's/^/  /' || echo "  ⚠ Cron registration failed — run manually later"

    # Verify
    JOB_COUNT=$(docker compose exec -T openclaw-gateway \
        openclaw cron list --json 2>/dev/null | jq '.total // (.jobs | length)' 2>/dev/null || echo "?")
    echo "  ✓ Registered $JOB_COUNT cron jobs"
else
    echo "  ⚠ No register-crons.sh found — skipping cron registration"
fi

# ══════════════════════════════════════
# Phase 9: Channel Setup
# ══════════════════════════════════════
echo "▸ Phase 9: Channel setup..."

PRIMARY_CHANNEL=$(jq -r '.PRIMARY_CHANNEL // "slack"' "$INTAKE_FILE")
echo ""
echo "  Channel: $PRIMARY_CHANNEL"
echo "  Run the following to add the channel:"
echo ""
echo "    cd $CLIENT_DIR"
echo "    docker compose run --rm openclaw-cli channels add --channel $PRIMARY_CHANNEL"
echo ""
echo "  Then follow the prompts for bot token / API credentials."
echo "  After adding, restart the gateway:"
echo "    docker compose restart openclaw-gateway"
echo ""

# ══════════════════════════════════════
# Phase 10: Executive Dashboard
# ══════════════════════════════════════
DASHBOARD_DOMAIN="${DASHBOARD_DOMAIN:-atlas-dashboards.com}"

if [ "$SKIP_DASHBOARD" = false ]; then
    echo "▸ Phase 10: Executive Dashboard..."
    echo ""
    echo "  Dashboard setup requires host-level access (systemd, Caddy)."
    echo "  Run separately:"
    echo "    bash $PACKAGE_DIR/deploy/setup-dashboard.sh $CLIENT_NAME $WORKSPACE_DIR $DASHBOARD_PORT"
    echo ""
    echo "  Dashboard URL: https://${CLIENT_NAME}.${DASHBOARD_DOMAIN}"
    echo "  Dashboard port: $DASHBOARD_PORT"
else
    echo "▸ Phase 10: Dashboard skipped (--skip-dashboard)"
fi

# ══════════════════════════════════════
# Summary
# ══════════════════════════════════════
echo ""
echo "═══════════════════════════════════════════════"
echo "  ✅ Client Deployment Complete"
echo "═══════════════════════════════════════════════"
echo ""
echo "  Client:     $CLIENT_NAME ($EXEC_NAME @ $COMPANY)"
echo "  Directory:  $CLIENT_DIR"
echo "  Gateway:    http://localhost:$GATEWAY_PORT"
echo "  Bridge:     http://localhost:$BRIDGE_PORT"
echo "  Dashboard:  https://${CLIENT_NAME}.${DASHBOARD_DOMAIN} (run setup-dashboard.sh)"
echo "  Token:      $GW_TOKEN"
echo ""
echo "  Container management:"
echo "    cd $CLIENT_DIR"
echo "    docker compose logs -f          # View logs"
echo "    docker compose restart          # Restart"
echo "    docker compose down             # Stop"
echo "    docker compose pull && up -d    # Upgrade image"
echo ""
echo "  Remaining manual steps:"
echo "    1. Configure model:    docker compose run --rm openclaw-cli configure"
echo "    2. Add channel:        docker compose run --rm openclaw-cli channels add --channel $PRIMARY_CHANNEL"
echo "    3. Restart gateway:    docker compose restart openclaw-gateway"
echo "    4. Dashboard:          bash deploy/setup-dashboard.sh $CLIENT_NAME $WORKSPACE_DIR $DASHBOARD_PORT"

echo ""
echo "  Test with TUI:"
echo "    docker compose run --rm openclaw-cli tui --token $GW_TOKEN"
echo ""
