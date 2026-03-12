#!/usr/bin/env bash
# setup-dashboard.sh — Atlas EA Agent — Dashboard Access Setup
# Makes the Executive Dashboard live via Caddy reverse proxy with auto-SSL.
#
# Prerequisites:
#   - install-a.sh already ran (dashboard source copied + built)
#   - generate-config.sh already ran (tokens replaced, .env.local created)
#   - Caddy installed and running on host
#   - Wildcard DNS: *.atlas-dashboards.com → VPS IP
#   - Google OAuth client credentials ready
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
# Phase 1: Auth.js Environment Config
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

# Generate NEXTAUTH_SECRET if not already set
if ! grep -q "NEXTAUTH_SECRET" "$ENV_FILE" 2>/dev/null; then
    NEXTAUTH_SECRET=$(openssl rand -base64 32)
    cat >> "$ENV_FILE" << EOF

# Auth.js (NextAuth) — Google OAuth
NEXTAUTH_SECRET=$NEXTAUTH_SECRET
EOF
    echo "  Generated NEXTAUTH_SECRET"
fi

# Set NEXTAUTH_URL
if grep -q "NEXTAUTH_URL" "$ENV_FILE" 2>/dev/null; then
    # Update existing value
    sed -i "s|^NEXTAUTH_URL=.*|NEXTAUTH_URL=$PUBLIC_URL|" "$ENV_FILE"
    echo "  Updated NEXTAUTH_URL=$PUBLIC_URL"
else
    echo "NEXTAUTH_URL=$PUBLIC_URL" >> "$ENV_FILE"
    echo "  Set NEXTAUTH_URL=$PUBLIC_URL"
fi

# Prompt for Google OAuth if not set
if ! grep -q "GOOGLE_CLIENT_ID" "$ENV_FILE" 2>/dev/null; then
    echo ""
    echo "  Google OAuth credentials needed for dashboard login."
    echo "  Create at: https://console.cloud.google.com/apis/credentials"
    echo "  Authorized redirect URI: ${PUBLIC_URL}/api/auth/callback/google"
    echo ""
    read -rp "  Google Client ID: " GOOGLE_CLIENT_ID
    read -rp "  Google Client Secret: " GOOGLE_CLIENT_SECRET
    read -rp "  Allowed emails (comma-separated): " ALLOWED_EMAILS

    cat >> "$ENV_FILE" << EOF
GOOGLE_CLIENT_ID=$GOOGLE_CLIENT_ID
GOOGLE_CLIENT_SECRET=$GOOGLE_CLIENT_SECRET
ALLOWED_EMAILS=$ALLOWED_EMAILS
EOF
    echo "  Google OAuth configured"
else
    echo "  Google OAuth already configured"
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
Environment=AUTH_TRUST_HOST=true
Environment=WORKSPACE_PATH=$WORKSPACE
${CLIENT_COMPOSE_DIR:+Environment=DOCKER_COMPOSE_DIR=$CLIENT_COMPOSE_DIR}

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
echo "  Auth:        Google OAuth (email allowlist)"
echo ""
echo "  Next steps:"
echo "  1. Add redirect URI to Google OAuth client:"
echo "     ${PUBLIC_URL}/api/auth/callback/google"
echo "  2. Test login from a non-VPS device"
echo "  3. Verify only allowlisted emails can sign in"
echo ""
