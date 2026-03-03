#!/usr/bin/env bash
# setup-dashboard.sh — Atlas EA Agent — Executive Dashboard Setup (Version A: Local)
# Installs and configures the Executive Dashboard on the same VPS as the agent.
#
# Prerequisites:
#   - Node.js 18+
#   - npm
#   - Agent workspace already set up (install-a.sh + generate-config.sh done)
#
# Usage: setup-dashboard.sh [workspace-path] [port]

set -euo pipefail

WORKSPACE="${1:-${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}}"
PORT="${2:-18801}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"
DASHBOARD_SRC="$PACKAGE_DIR/mission-control/local"
DASHBOARD_DEST="$WORKSPACE/projects/executive-dashboard"
SERVICE_NAME="executive-dashboard"

echo "═══════════════════════════════════════════"
echo "  Executive Dashboard — Local Setup"
echo "═══════════════════════════════════════════"
echo ""
echo "Source:  $DASHBOARD_SRC"
echo "Target:  $DASHBOARD_DEST"
echo "Port:    $PORT"
echo ""

# ──────────────────────────────────────
# Phase 1: Copy Dashboard Source
# ──────────────────────────────────────
echo "▸ Phase 1: Setting up dashboard source..."

if [ ! -d "$DASHBOARD_SRC/src" ]; then
    echo "  ⚠ Dashboard source not found in package."
    echo "  The agent will clone the dashboard template during onboarding."
    echo "  For now, creating placeholder directory..."
    mkdir -p "$DASHBOARD_DEST"
    echo "  ✓ Directory created at $DASHBOARD_DEST"
else
    mkdir -p "$DASHBOARD_DEST"
    cp -r "$DASHBOARD_SRC"/* "$DASHBOARD_DEST/"
    echo "  ✓ Dashboard source copied"
fi

# ──────────────────────────────────────
# Phase 2: Apply Theme Config
# ──────────────────────────────────────
echo ""
echo "▸ Phase 2: Applying theme configuration..."

ENV_FILE="$DASHBOARD_DEST/.env.local"

# Check if generate-config.sh already created .env.local
if [ -f "$WORKSPACE/projects/mission-control/.env.local" ]; then
    # Copy from the generate-config output location
    cp "$WORKSPACE/projects/mission-control/.env.local" "$ENV_FILE" 2>/dev/null || true
    echo "  ✓ Theme config applied from onboarding"
elif [ ! -f "$ENV_FILE" ]; then
    cat > "$ENV_FILE" << 'ENVEOF'
# Executive Dashboard — Theme Config
# Edit these to customize branding
NEXT_PUBLIC_APP_NAME=Executive Dashboard
NEXT_PUBLIC_ORG_NAME=My Company
ENVEOF
    echo "  ✓ Default theme config created (edit .env.local to customize)"
else
    echo "  · .env.local already exists, skipping"
fi

# Add workspace path for API routes
if ! grep -q "WORKSPACE_PATH" "$ENV_FILE" 2>/dev/null; then
    echo "" >> "$ENV_FILE"
    echo "# Workspace path for API routes" >> "$ENV_FILE"
    echo "WORKSPACE_PATH=$WORKSPACE" >> "$ENV_FILE"
fi

# Add port
if ! grep -q "PORT" "$ENV_FILE" 2>/dev/null; then
    echo "PORT=$PORT" >> "$ENV_FILE"
fi

echo "  ✓ Environment configured"

# ──────────────────────────────────────
# Phase 3: Install Dependencies & Build
# ──────────────────────────────────────
echo ""
echo "▸ Phase 3: Installing dependencies..."

if [ -f "$DASHBOARD_DEST/package.json" ]; then
    cd "$DASHBOARD_DEST"
    npm install --production=false 2>&1 | tail -3
    echo "  ✓ Dependencies installed"

    echo ""
    echo "▸ Phase 4: Building..."
    npm run build 2>&1 | tail -5
    echo "  ✓ Build complete"
else
    echo "  ⚠ No package.json found — skipping install/build"
    echo "  The agent will set this up during onboarding."
fi

# ──────────────────────────────────────
# Phase 5: Systemd Service (optional)
# ──────────────────────────────────────
echo ""
echo "▸ Phase 5: Setting up systemd service..."

SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

if [ -f "$SERVICE_FILE" ]; then
    echo "  · Service already exists, skipping"
else
    # Check if we have sudo access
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
        echo "  ✓ Systemd service created and started (port $PORT)"
    else
        echo "  ⚠ No sudo access — skipping systemd setup"
        echo "  To start manually: cd $DASHBOARD_DEST && npx next start -p $PORT"
        echo ""
        echo "  To set up systemd later, run:"
        echo "  sudo bash $SCRIPT_DIR/setup-dashboard.sh"
    fi
fi

# ──────────────────────────────────────
# Summary
# ──────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ Executive Dashboard Setup Complete"
echo "═══════════════════════════════════════════"
echo ""
echo "  Dashboard: http://localhost:$PORT"
echo "  Location:  $DASHBOARD_DEST"
echo "  Config:    $ENV_FILE"
echo ""
echo "  To customize branding, edit .env.local:"
echo "    NEXT_PUBLIC_APP_NAME=My Dashboard"
echo "    NEXT_PUBLIC_ORG_NAME=My Company"
echo ""
echo "  Then rebuild: cd $DASHBOARD_DEST && npm run build"
echo "  And restart:  sudo systemctl restart $SERVICE_NAME"
echo ""
