#!/usr/bin/env bash
# setup-dashboard.sh — Atlas EA Agent — Dashboard Access Setup
# Makes the Executive Dashboard live and accessible: systemd, Tailscale Funnel, Auth.js config.
#
# Prerequisites:
#   - install-a.sh already ran (dashboard source copied + built)
#   - generate-config.sh already ran (tokens replaced, .env.local created)
#   - Tailscale installed and logged in on the host
#   - Google OAuth client credentials ready
#
# Usage: setup-dashboard.sh [workspace-path] [port]

set -euo pipefail

WORKSPACE="${1:-${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}}"
PORT="${2:-18801}"
DASHBOARD_DEST="$WORKSPACE/projects/executive-dashboard"
SERVICE_NAME="executive-dashboard"
ENV_FILE="$DASHBOARD_DEST/.env.local"

echo "═══════════════════════════════════════════"
echo "  Executive Dashboard — Access Setup"
echo "═══════════════════════════════════════════"
echo ""
echo "  Dashboard: $DASHBOARD_DEST"
echo "  Port:      $PORT"
echo ""

# Verify dashboard exists
if [ ! -f "$DASHBOARD_DEST/package.json" ]; then
    echo "❌ Dashboard not found at $DASHBOARD_DEST"
    echo "   Run install-a.sh first to copy and build the dashboard."
    exit 1
fi

# ──────────────────────────────────────
# Phase 1: Auth.js Environment Config
# ──────────────────────────────────────
echo "▸ Phase 1: Configuring authentication..."

# Generate NEXTAUTH_SECRET if not already set
if ! grep -q "NEXTAUTH_SECRET" "$ENV_FILE" 2>/dev/null; then
    NEXTAUTH_SECRET=$(openssl rand -base64 32)
    cat >> "$ENV_FILE" << EOF

# Auth.js (NextAuth) — Google OAuth
NEXTAUTH_SECRET=$NEXTAUTH_SECRET
EOF
    echo "  ✓ Generated NEXTAUTH_SECRET"
fi

# Prompt for Google OAuth if not set
if ! grep -q "GOOGLE_CLIENT_ID" "$ENV_FILE" 2>/dev/null; then
    echo ""
    echo "  Google OAuth credentials needed for dashboard login."
    echo "  Create at: https://console.cloud.google.com/apis/credentials"
    echo ""
    read -rp "  Google Client ID: " GOOGLE_CLIENT_ID
    read -rp "  Google Client Secret: " GOOGLE_CLIENT_SECRET
    read -rp "  Allowed emails (comma-separated): " ALLOWED_EMAILS

    cat >> "$ENV_FILE" << EOF
GOOGLE_CLIENT_ID=$GOOGLE_CLIENT_ID
GOOGLE_CLIENT_SECRET=$GOOGLE_CLIENT_SECRET
ALLOWED_EMAILS=$ALLOWED_EMAILS
EOF
    echo "  ✓ Google OAuth configured"
else
    echo "  · Google OAuth already configured"
fi

# ──────────────────────────────────────
# Phase 2: Tailscale Funnel
# ──────────────────────────────────────
echo ""
echo "▸ Phase 2: Setting up Tailscale Funnel..."

if command -v tailscale &>/dev/null; then
    # Get the Funnel URL
    FUNNEL_HOSTNAME=$(tailscale status --json 2>/dev/null | grep -o '"DNSName":"[^"]*"' | head -1 | cut -d'"' -f4 | sed 's/\.$//')
    FUNNEL_URL="https://${FUNNEL_HOSTNAME}:${PORT}"

    echo "  Funnel URL: $FUNNEL_URL"

    # Set NEXTAUTH_URL
    if ! grep -q "NEXTAUTH_URL" "$ENV_FILE" 2>/dev/null; then
        echo "NEXTAUTH_URL=$FUNNEL_URL" >> "$ENV_FILE"
        echo "  ✓ NEXTAUTH_URL set to $FUNNEL_URL"
    fi

    # Start Funnel in background
    tailscale funnel --bg "$PORT" 2>/dev/null && echo "  ✓ Tailscale Funnel started on port $PORT" || {
        echo "  ⚠ Funnel failed — check that Funnel is enabled in your Tailscale ACL policy"
        echo "  Manual command: tailscale funnel --bg $PORT"
    }

    echo ""
    echo "  ⚠ Add this redirect URI to your Google OAuth client:"
    echo "    ${FUNNEL_URL}/api/auth/callback/google"
else
    echo "  ⚠ Tailscale not found — skipping Funnel setup"
    echo "  Install Tailscale first, then re-run this script."
    echo "  Or set NEXTAUTH_URL manually in $ENV_FILE"
fi

# ──────────────────────────────────────
# Phase 3: Rebuild (picks up auth env vars)
# ──────────────────────────────────────
echo ""
echo "▸ Phase 3: Rebuilding dashboard with auth config..."

cd "$DASHBOARD_DEST"
npm run build 2>&1 | tail -5
echo "  ✓ Build complete"

# ──────────────────────────────────────
# Phase 4: Systemd Service
# ──────────────────────────────────────
echo ""
echo "▸ Phase 4: Setting up systemd service..."

SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

if [ -f "$SERVICE_FILE" ]; then
    echo "  · Service already exists — restarting..."
    sudo systemctl restart "$SERVICE_NAME"
    echo "  ✓ Service restarted"
else
    if sudo -n true 2>/dev/null; then
        sudo tee "$SERVICE_FILE" > /dev/null << SVCEOF
[Unit]
Description=Executive Dashboard (Atlas EA Agent)
After=network.target

[Service]
Type=simple
User=$(whoami)
WorkingDirectory=$DASHBOARD_DEST
ExecStart=$(which npx) next start -p $PORT
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
SVCEOF

        sudo systemctl daemon-reload
        sudo systemctl enable "$SERVICE_NAME"
        sudo systemctl start "$SERVICE_NAME"
        echo "  ✓ Systemd service created and started"
    else
        echo "  ⚠ No sudo access — skipping systemd setup"
        echo "  Start manually: cd $DASHBOARD_DEST && npx next start -p $PORT"
    fi
fi

# ──────────────────────────────────────
# Summary
# ──────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ Dashboard Access Setup Complete"
echo "═══════════════════════════════════════════"
echo ""
if [ -n "${FUNNEL_URL:-}" ]; then
    echo "  Public URL:  $FUNNEL_URL"
fi
echo "  Local URL:   http://localhost:$PORT"
echo "  Auth:        Google OAuth (email allowlist)"
echo "  Config:      $ENV_FILE"
echo ""
echo "  Next steps:"
echo "  1. Add redirect URI to Google OAuth client"
echo "  2. Test login from a non-VPS device"
echo "  3. Verify only allowlisted emails can sign in"
echo ""
