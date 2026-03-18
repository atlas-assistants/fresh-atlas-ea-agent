#!/usr/bin/env bash
# setup-dashboard.sh — Atlas EA Agent — Dashboard Access Setup
# Makes the Executive Dashboard live via Caddy reverse proxy with auto-SSL.
#
# Prerequisites:
#   - install-a.sh already ran (dashboard source copied + built)
#   - generate-config.sh already ran (tokens replaced, .env.local created)
#   - Caddy installed and running on host
#   - Wildcard DNS: *.atlas-dashboards.com → VPS IP
#
# Usage: setup-dashboard.sh <agent-name> [workspace-path] [port]
#
# Example: setup-dashboard.sh max ~/clients/max/openclaw-home/.openclaw/workspace 19102

set -euo pipefail

AGENT_NAME="${1:-}"
WORKSPACE="${2:-${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}}"
PORT="${3:-18801}"
DASHBOARD_DOMAIN="${DASHBOARD_DOMAIN:-atlas-dashboards.com}"
CADDY_CLIENTS_DIR="/etc/caddy/clients"

DASHBOARD_DEST="$WORKSPACE/executive-dashboard"
SERVICE_NAME="dashboard-${AGENT_NAME}"
ENV_FILE="$DASHBOARD_DEST/.env.local"
PUBLIC_URL="https://${AGENT_NAME}.${DASHBOARD_DOMAIN}"

if [ -z "$AGENT_NAME" ]; then
    echo "ERROR: agent-name is required"
    echo "Usage: setup-dashboard.sh <agent-name> [workspace-path] [port]"
    exit 1
fi

echo "═══════════════════════════════════════════"
echo "  Executive Dashboard — Access Setup"
echo "═══════════════════════════════════════════"
echo ""
echo "  Agent:     $AGENT_NAME"
echo "  Dashboard: $DASHBOARD_DEST"
echo "  Port:      $PORT"
echo "  URL:       $PUBLIC_URL"
echo ""

# Verify dashboard exists
if [ ! -f "$DASHBOARD_DEST/package.json" ]; then
    echo "ERROR: Dashboard not found at $DASHBOARD_DEST"
    echo "   Run install-a.sh first to copy and build the dashboard."
    exit 1
fi

# ──────────────────────────────────────
# Phase 1: Authentication Setup
# ──────────────────────────────────────
echo "Phase 1: Configuring authentication..."

# Set WORKSPACE_PATH so dashboard reads the correct client's databases
if grep -q "WORKSPACE_PATH" "$ENV_FILE" 2>/dev/null; then
    sed -i "s|^WORKSPACE_PATH=.*|WORKSPACE_PATH=$WORKSPACE|" "$ENV_FILE"
else
    echo "" >> "$ENV_FILE"
    echo "# Workspace path (dashboard reads SQLite DBs from here)" >> "$ENV_FILE"
    echo "WORKSPACE_PATH=$WORKSPACE" >> "$ENV_FILE"
fi
echo "  Set WORKSPACE_PATH=$WORKSPACE"

# Set DOCKER_COMPOSE_DIR if this is a Docker-deployed client
# The dashboard uses this to route openclaw CLI calls through the container
CLIENT_COMPOSE_DIR="${DOCKER_COMPOSE_DIR:-}"
if [ -z "$CLIENT_COMPOSE_DIR" ]; then
    # Auto-detect: if workspace is under ~/clients/<name>/, derive compose dir
    case "$WORKSPACE" in
        */clients/*/openclaw-home/.openclaw/workspace)
            CLIENT_COMPOSE_DIR=$(echo "$WORKSPACE" | sed 's|/openclaw-home/.openclaw/workspace$||')
            ;;
    esac
fi
if [ -n "$CLIENT_COMPOSE_DIR" ]; then
    if grep -q "DOCKER_COMPOSE_DIR" "$ENV_FILE" 2>/dev/null; then
        sed -i "s|^DOCKER_COMPOSE_DIR=.*|DOCKER_COMPOSE_DIR=$CLIENT_COMPOSE_DIR|" "$ENV_FILE"
    else
        echo "" >> "$ENV_FILE"
        echo "# Docker client — routes openclaw CLI calls through the container" >> "$ENV_FILE"
        echo "DOCKER_COMPOSE_DIR=$CLIENT_COMPOSE_DIR" >> "$ENV_FILE"
    fi
    echo "  Set DOCKER_COMPOSE_DIR=$CLIENT_COMPOSE_DIR"
fi

# Generate SESSION_SECRET if not already set
if ! grep -q "SESSION_SECRET" "$ENV_FILE" 2>/dev/null; then
    SESSION_SECRET=$(openssl rand -base64 32)
    cat >> "$ENV_FILE" << EOF

# Session auth
SESSION_SECRET=$SESSION_SECRET
SESSION_COOKIE_NAME=atlas-dashboard-session
SESSION_DURATION_DAYS=30
EOF
    echo "  Generated SESSION_SECRET"
fi

# Initialize auth.db if it doesn't exist
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"
AUTH_DB="$WORKSPACE/db/auth.db"
AUTH_SCHEMA="$PACKAGE_DIR/db/sqlite/schemas/auth.sql"

if [ ! -f "$AUTH_DB" ] || [ ! -s "$AUTH_DB" ]; then
    sqlite3 "$AUTH_DB" < "$AUTH_SCHEMA"
    echo "  Created auth.db"
fi

# Seed dashboard users if auth.db has no users
USER_COUNT=$(sqlite3 "$AUTH_DB" "SELECT COUNT(*) FROM users;")
if [ "$USER_COUNT" -eq 0 ]; then
    echo ""
    echo "  Dashboard user accounts"
    echo "  ───────────────────────"

    # Node.js is available since install-a.sh already ran npm install
    NODE_BIN=$(which node)

    # Executive user (required)
    read -rp "  Executive email: " EXEC_EMAIL
    read -rsp "  Executive password: " EXEC_PASSWORD
    echo ""
    read -rp "  Executive display name: " EXEC_NAME

    EXEC_HASH=$(cd "$DASHBOARD_DEST" && "$NODE_BIN" -e "require('bcryptjs').hash(process.argv[1], 12).then(h => console.log(h))" "$EXEC_PASSWORD")
    sqlite3 "$AUTH_DB" "INSERT INTO users (email, password_hash, full_name, role) VALUES ('$(echo "$EXEC_EMAIL" | sed "s/'/''/g")', '$EXEC_HASH', '$(echo "$EXEC_NAME" | sed "s/'/''/g")', 'admin');"
    echo "  ✓ Created executive account: $EXEC_EMAIL"

    # EA user (optional)
    read -rp "  EA email (Enter to skip): " EA_EMAIL
    if [ -n "$EA_EMAIL" ]; then
        read -rsp "  EA password: " EA_PASSWORD
        echo ""
        read -rp "  EA display name: " EA_NAME

        EA_HASH=$(cd "$DASHBOARD_DEST" && "$NODE_BIN" -e "require('bcryptjs').hash(process.argv[1], 12).then(h => console.log(h))" "$EA_PASSWORD")
        sqlite3 "$AUTH_DB" "INSERT INTO users (email, password_hash, full_name, role) VALUES ('$(echo "$EA_EMAIL" | sed "s/'/''/g")', '$EA_HASH', '$(echo "$EA_NAME" | sed "s/'/''/g")', 'viewer');"
        echo "  ✓ Created EA account: $EA_EMAIL"
    fi
else
    echo "  Dashboard users already configured ($USER_COUNT users)"
fi

# ──────────────────────────────────────
# Phase 2: Caddy Reverse Proxy
# ──────────────────────────────────────
echo ""
echo "Phase 2: Configuring Caddy reverse proxy..."

if [ ! -d "$CADDY_CLIENTS_DIR" ]; then
    echo "  ERROR: Caddy clients dir not found at $CADDY_CLIENTS_DIR"
    echo "  Run: sudo mkdir -p $CADDY_CLIENTS_DIR && sudo chown $(whoami) $CADDY_CLIENTS_DIR"
    exit 1
fi

CADDY_CONFIG="$CADDY_CLIENTS_DIR/${AGENT_NAME}.caddy"

cat > "$CADDY_CONFIG" << CADDYEOF
${AGENT_NAME}.${DASHBOARD_DOMAIN} {
    reverse_proxy localhost:${PORT}
}
CADDYEOF

echo "  Wrote $CADDY_CONFIG"

# Reload Caddy to pick up new config
if sudo -n systemctl reload caddy 2>/dev/null; then
    echo "  Caddy reloaded"
else
    echo "  WARNING: Could not reload Caddy (no sudo). Run: sudo systemctl reload caddy"
fi

# ──────────────────────────────────────
# Phase 3: Rebuild (picks up auth env vars)
# ──────────────────────────────────────
echo ""
echo "Phase 3: Rebuilding dashboard with auth config..."

cd "$DASHBOARD_DEST"
npm run build 2>&1 | tail -5
echo "  Build complete"

# ──────────────────────────────────────
# Phase 4: Systemd Service
# ──────────────────────────────────────
echo ""
echo "Phase 4: Setting up systemd service..."

SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

if [ -f "$SERVICE_FILE" ]; then
    echo "  Service already exists — restarting..."
    sudo systemctl restart "$SERVICE_NAME"
    echo "  Service restarted"
else
    if sudo -n true 2>/dev/null; then
        sudo tee "$SERVICE_FILE" > /dev/null << SVCEOF
[Unit]
Description=Executive Dashboard — ${AGENT_NAME}
After=network.target

[Service]
Type=simple
User=$(whoami)
WorkingDirectory=$DASHBOARD_DEST
ExecStart=$(which npx) next start -p $PORT -H 127.0.0.1
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production
Environment=PORT=$PORT
Environment=WORKSPACE_PATH=$WORKSPACE
${CLIENT_COMPOSE_DIR:+Environment=DOCKER_COMPOSE_DIR=$CLIENT_COMPOSE_DIR}
Environment=SESSION_SECRET=$(grep '^SESSION_SECRET=' "$ENV_FILE" | cut -d= -f2-)
Environment=SESSION_COOKIE_NAME=atlas-dashboard-session
Environment=SESSION_DURATION_DAYS=30

[Install]
WantedBy=multi-user.target
SVCEOF

        sudo systemctl daemon-reload
        sudo systemctl enable "$SERVICE_NAME"
        sudo systemctl start "$SERVICE_NAME"
        echo "  Systemd service created and started"
    else
        echo "  WARNING: No sudo access — skipping systemd setup"
        echo "  Start manually: cd $DASHBOARD_DEST && npx next start -p $PORT -H 127.0.0.1"
    fi
fi

# ──────────────────────────────────────
# Summary
# ──────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════"
echo "  Dashboard Setup Complete"
echo "═══════════════════════════════════════════"
echo ""
echo "  Public URL:  $PUBLIC_URL"
echo "  Local:       http://127.0.0.1:$PORT"
echo "  Service:     $SERVICE_NAME"
echo "  Caddy conf:  $CADDY_CONFIG"
echo "  Auth:        Email/password (users in auth.db)"
echo ""
echo "  Next steps:"
echo "  1. Test login at $PUBLIC_URL from a non-VPS device"
echo "  2. Verify dashboard loads and shows correct data"
echo ""
