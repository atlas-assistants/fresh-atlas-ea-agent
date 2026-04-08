#!/usr/bin/env bash
# setup-vps.sh — Atlas EA Agent — VPS Prerequisites Setup
# Prepares a fresh Ubuntu 24.04 VPS with everything needed to run deploy-client.sh.
#
# Usage: sudo bash setup-vps.sh [options]
#
# Options:
#   --public-ip <ip>       VPS public IP for Caddy (default: auto-detect)
#   --deploy-user <name>   Deploy user to create (default: deploy)
#   --repo-url <url>       Git repo URL (default: https://github.com/colin-atlas/atlas-ea-agent.git)
#   --repo-branch <branch> Git branch (default: main)
#   --domain <domain>      Dashboard domain (default: atlas-dashboards.com)
#   --help                 Show this help
#
# Safe to re-run — skips already-completed steps.

set -euo pipefail

# ══════════════════════════════════════
# Parse Arguments
# ══════════════════════════════════════
PUBLIC_IP=""
DEPLOY_USER=""
REPO_URL=""
REPO_BRANCH=""
DASHBOARD_DOMAIN=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --public-ip)    PUBLIC_IP="$2"; shift 2 ;;
        --deploy-user)  DEPLOY_USER="$2"; shift 2 ;;
        --repo-url)     REPO_URL="$2"; shift 2 ;;
        --repo-branch)  REPO_BRANCH="$2"; shift 2 ;;
        --domain)       DASHBOARD_DOMAIN="$2"; shift 2 ;;
        --help|-h)
            sed -n '2,/^$/p' "$0" | sed 's/^# \?//'
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

# ══════════════════════════════════════
# Preflight Checks
# ══════════════════════════════════════
if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Run as root or with sudo"
    exit 1
fi

if ! grep -q 'Ubuntu' /etc/os-release 2>/dev/null; then
    echo "WARNING: This script is designed for Ubuntu 24.04. Proceeding anyway..."
fi

echo "═══════════════════════════════════════════"
echo "  Atlas EA Agent — VPS Setup"
echo "═══════════════════════════════════════════"
echo ""

# ══════════════════════════════════════
# Interactive Prompts (if not passed as flags)
# ══════════════════════════════════════

# Public IP
if [ -z "$PUBLIC_IP" ]; then
    DETECTED_IP=$(curl -4s --max-time 10 ifconfig.me 2>/dev/null || true)
    if [ -n "$DETECTED_IP" ]; then
        read -rp "  Public IP [$DETECTED_IP]: " INPUT_IP
        PUBLIC_IP="${INPUT_IP:-$DETECTED_IP}"
    else
        read -rp "  Public IP: " PUBLIC_IP
    fi
    if [ -z "$PUBLIC_IP" ]; then
        echo "ERROR: Public IP is required"
        exit 1
    fi
fi

# Dashboard domain
if [ -z "$DASHBOARD_DOMAIN" ]; then
    read -rp "  Dashboard domain [atlas-dashboards.com]: " INPUT_DOMAIN
    DASHBOARD_DOMAIN="${INPUT_DOMAIN:-atlas-dashboards.com}"
fi

# Deploy user
if [ -z "$DEPLOY_USER" ]; then
    read -rp "  Deploy user [deploy]: " INPUT_USER
    DEPLOY_USER="${INPUT_USER:-deploy}"
fi

# Repo URL
if [ -z "$REPO_URL" ]; then
    read -rp "  Repo URL [https://github.com/colin-atlas/atlas-ea-agent.git]: " INPUT_REPO
    REPO_URL="${INPUT_REPO:-https://github.com/colin-atlas/atlas-ea-agent.git}"
fi

# Repo branch
if [ -z "$REPO_BRANCH" ]; then
    read -rp "  Repo branch [main]: " INPUT_BRANCH
    REPO_BRANCH="${INPUT_BRANCH:-main}"
fi

# Deploy user password
DEPLOY_PASSWORD=""
while [ -z "$DEPLOY_PASSWORD" ]; do
    read -rsp "  Deploy user password: " DEPLOY_PASSWORD
    echo ""
    read -rsp "  Confirm password: " DEPLOY_PASSWORD_CONFIRM
    echo ""
    if [ "$DEPLOY_PASSWORD" != "$DEPLOY_PASSWORD_CONFIRM" ]; then
        echo "  Passwords do not match, try again."
        DEPLOY_PASSWORD=""
    fi
done

echo ""
echo "  Public IP:    $PUBLIC_IP"
echo "  Domain:       *.$DASHBOARD_DOMAIN"
echo "  Deploy user:  $DEPLOY_USER"
echo "  Repo:         $REPO_URL ($REPO_BRANCH)"
echo ""
read -rp "  Proceed? [Y/n]: " CONFIRM
if [[ "${CONFIRM,,}" == "n" ]]; then
    echo "Aborted."
    exit 0
fi
echo ""

# ══════════════════════════════════════
# Phase 1: System Update & Base Packages
# ══════════════════════════════════════
echo "Phase 1: System update & base packages..."

apt update -qq
apt upgrade -y -qq

PACKAGES="curl wget git jq sqlite3 build-essential unzip"
apt install -y -qq $PACKAGES

echo "  ✓ Base packages installed"

# ══════════════════════════════════════
# Phase 2: Deploy User
# ══════════════════════════════════════
echo "Phase 2: Deploy user..."

if id "$DEPLOY_USER" &>/dev/null; then
    echo "  User '$DEPLOY_USER' already exists — skipping"
else
    adduser --disabled-password --gecos "" "$DEPLOY_USER"
    echo "  ✓ Created user '$DEPLOY_USER'"
fi

# Set password (always, even if user already existed)
echo "$DEPLOY_USER:$DEPLOY_PASSWORD" | chpasswd
echo "  ✓ Password set"

# Ensure sudo group membership
if ! groups "$DEPLOY_USER" | grep -q '\bsudo\b'; then
    usermod -aG sudo "$DEPLOY_USER"
    echo "  ✓ Added '$DEPLOY_USER' to sudo group"
fi

# Copy SSH keys from root if deploy user has none
DEPLOY_HOME=$(eval echo "~$DEPLOY_USER")
if [ ! -f "$DEPLOY_HOME/.ssh/authorized_keys" ] && [ -f /root/.ssh/authorized_keys ]; then
    mkdir -p "$DEPLOY_HOME/.ssh"
    cp /root/.ssh/authorized_keys "$DEPLOY_HOME/.ssh/authorized_keys"
    chmod 700 "$DEPLOY_HOME/.ssh"
    chmod 600 "$DEPLOY_HOME/.ssh/authorized_keys"
    chown -R "$DEPLOY_USER:$DEPLOY_USER" "$DEPLOY_HOME/.ssh"
    echo "  ✓ Copied SSH keys from root"
fi

echo "  ✓ Deploy user ready"

# ══════════════════════════════════════
# Phase 3: Node.js 22
# ══════════════════════════════════════
echo "Phase 3: Node.js 22..."

if node --version 2>/dev/null | grep -q 'v22'; then
    echo "  Already installed ($(node --version)) — skipping"
else
    curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
    apt install -y -qq nodejs
    echo "  ✓ Installed Node.js $(node --version)"
fi

# ══════════════════════════════════════
# Phase 4: Docker
# ══════════════════════════════════════
echo "Phase 4: Docker..."

if command -v docker &>/dev/null; then
    echo "  Already installed ($(docker --version | cut -d' ' -f3 | tr -d ',')) — skipping"
else
    curl -fsSL https://get.docker.com | sh
    echo "  ✓ Installed Docker"
fi

# Ensure deploy user is in docker group
if ! id "$DEPLOY_USER" | grep -q '\bdocker\b'; then
    usermod -aG docker "$DEPLOY_USER"
    echo "  ✓ Added '$DEPLOY_USER' to docker group"
fi

# Verify compose is available
if ! docker compose version &>/dev/null; then
    echo "  WARNING: docker compose plugin not found — deploy-client.sh requires it"
fi

echo "  ✓ Docker ready"

# ══════════════════════════════════════
# Phase 5: UFW Firewall
# ══════════════════════════════════════
echo "Phase 5: UFW firewall..."

apt install -y -qq ufw

ufw default deny incoming >/dev/null 2>&1
ufw default allow outgoing >/dev/null 2>&1

# Add rules (idempotent — ufw skips duplicates)
ufw allow ssh >/dev/null 2>&1
ufw allow 80/tcp >/dev/null 2>&1
ufw allow 443/tcp >/dev/null 2>&1

# Enable if not already active
if ! ufw status | grep -q 'Status: active'; then
    ufw --force enable >/dev/null 2>&1
fi

echo "  ✓ UFW active (SSH, HTTP, HTTPS)"
echo ""
echo "  ⚠ IMPORTANT: Docker port publishing bypasses UFW."
echo "    All container ports MUST bind to 127.0.0.1."
echo "    deploy-client.sh enforces this automatically."
echo ""

# ══════════════════════════════════════
# Phase 6: Caddy
# ══════════════════════════════════════
echo "Phase 6: Caddy..."

if command -v caddy &>/dev/null; then
    echo "  Already installed ($(caddy version | cut -d' ' -f1)) — skipping install"
else
    apt install -y -qq debian-keyring debian-archive-keyring apt-transport-https
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg 2>/dev/null
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | tee /etc/apt/sources.list.d/caddy-stable.list >/dev/null
    apt update -qq
    apt install -y -qq caddy
    echo "  ✓ Installed Caddy"
fi

# Create clients config directory
mkdir -p /etc/caddy/clients

# Write Caddyfile if it doesn't have our import line
if ! grep -q 'import /etc/caddy/clients/\*.caddy' /etc/caddy/Caddyfile 2>/dev/null; then
    cat > /etc/caddy/Caddyfile <<CADDYEOF
{
    default_bind $PUBLIC_IP
}

# Atlas EA Agent — Dashboard Reverse Proxy
# Each client gets a per-agent .caddy file in /etc/caddy/clients/
import /etc/caddy/clients/*.caddy
CADDYEOF
    echo "  ✓ Wrote Caddyfile (default_bind $PUBLIC_IP)"
else
    # Check if default_bind IP matches
    CURRENT_IP=$(grep 'default_bind' /etc/caddy/Caddyfile 2>/dev/null | awk '{print $2}' || true)
    if [ -n "$CURRENT_IP" ] && [ "$CURRENT_IP" != "$PUBLIC_IP" ]; then
        echo "  ⚠ Caddyfile exists with default_bind $CURRENT_IP (expected $PUBLIC_IP)"
        echo "    Update manually if IP changed: sudo sed -i 's/default_bind .*/default_bind $PUBLIC_IP/' /etc/caddy/Caddyfile"
    else
        echo "  Caddyfile already configured — skipping"
    fi
fi

systemctl enable caddy >/dev/null 2>&1
systemctl reload caddy 2>/dev/null || systemctl start caddy

echo "  ✓ Caddy running"

# ══════════════════════════════════════
# Phase 7: Clone Repo
# ══════════════════════════════════════
echo "Phase 7: Atlas EA Agent repo..."

REPO_DIR="$DEPLOY_HOME/atlas-ea-agent"

if [ -d "$REPO_DIR/.git" ]; then
    sudo -u "$DEPLOY_USER" git -C "$REPO_DIR" pull --ff-only origin "$REPO_BRANCH" 2>/dev/null || true
    echo "  Repo exists — pulled latest"
else
    sudo -u "$DEPLOY_USER" git clone --branch "$REPO_BRANCH" "$REPO_URL" "$REPO_DIR"
    echo "  ✓ Cloned repo to $REPO_DIR"
fi

chown -R "$DEPLOY_USER:$DEPLOY_USER" "$REPO_DIR"

# Create clients directory
sudo -u "$DEPLOY_USER" mkdir -p "$DEPLOY_HOME/clients"

echo "  ✓ Repo ready"

# ══════════════════════════════════════
# Summary
# ══════════════════════════════════════
echo ""
echo "═══════════════════════════════════════════"
echo "  VPS Setup Complete"
echo "═══════════════════════════════════════════"
echo ""
echo "  Public IP:     $PUBLIC_IP"
echo "  Deploy user:   $DEPLOY_USER"
echo "  Node.js:       $(node --version)"
echo "  Docker:        $(docker --version | cut -d' ' -f3 | tr -d ',')"
echo "  Caddy:         $(caddy version 2>/dev/null | cut -d' ' -f1 || echo 'installed')"
echo "  UFW:           active"
echo "  Repo:          $REPO_DIR"
echo "  Clients dir:   $DEPLOY_HOME/clients"
echo ""
echo "  Next steps:"
echo "  ─────────────────────────────────────"
echo "  1. DNS: Point *.$DASHBOARD_DOMAIN → $PUBLIC_IP"
echo "  2. Switch to deploy user: su - $DEPLOY_USER"
echo "  3. Deploy an agent:"
echo "     cd ~/atlas-ea-agent"
echo "     sg docker -c \"bash deploy/deploy-client.sh path/to/intake-values.json\""
echo ""
