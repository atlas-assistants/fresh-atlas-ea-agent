#!/usr/bin/env bash
# install-a.sh — Atlas EA Agent — Version A (SQLite) Installer
# Run on target VPS after OpenClaw is already installed
# Idempotent — safe to run multiple times
#
# Prerequisites:
#   - OpenClaw installed and running
#   - Node.js 18+
#   - sqlite3 CLI
#   - bash, sed, find, grep

set -euo pipefail

# Parse flags
FORCE=false
for arg in "$@"; do
    case "$arg" in
        --force) FORCE=true ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGE_DIR="$(dirname "$SCRIPT_DIR")"
WORKSPACE="${OPENCLAW_WORKSPACE:-$HOME/.openclaw/workspace}"

echo "═══════════════════════════════════════════"
echo "  Atlas EA Agent — Version A"
echo "  (SQLite)"
echo "═══════════════════════════════════════════"
echo ""
echo "Package: $PACKAGE_DIR"
echo "Target:  $WORKSPACE"
echo ""

# ──────────────────────────────────────
# Phase 1: Directory Structure
# ──────────────────────────────────────
echo "▸ Phase 1: Creating directory structure..."

mkdir -p "$WORKSPACE"/{memory/{archive,learnings},db,scripts,skills,reports,second-brain,meetings/{prep,debriefs},security-logs,config}

echo "  ✓ Directories created"

# ──────────────────────────────────────
# Phase 2: Workspace Files (templates)
# ──────────────────────────────────────
echo "▸ Phase 2: Copying workspace templates..."

# Reference docs go to second-brain/, identity docs stay at root
SECOND_BRAIN_DOCS="COMPANY TEAM EA ATLAS SECURITY ESCALATION WORKFLOWS"

for template in "$PACKAGE_DIR"/core/workspace/*-template.md; do
    filename=$(basename "$template" | sed 's/-template//')
    base=$(basename "$filename" .md)
    
    # Determine target: second-brain/ for reference docs, root for identity docs
    if echo "$SECOND_BRAIN_DOCS" | grep -qw "$base"; then
        target="$WORKSPACE/second-brain/$filename"
    else
        target="$WORKSPACE/$filename"
    fi
    
    if [ -f "$target" ] && [ "$FORCE" = false ]; then
        echo "  · $filename already exists, skipping (use --force to overwrite)"
    else
        cp "$template" "$target"
        echo "  ✓ $filename"
    fi
done

# Copy non-template files
if [ ! -f "$WORKSPACE/second-brain/VERSION.md" ] || [ "$FORCE" = true ]; then
    cp "$PACKAGE_DIR/VERSION.md" "$WORKSPACE/second-brain/VERSION.md" && echo "  ✓ VERSION.md"
fi

echo "  ✓ Workspace files ready"

# ──────────────────────────────────────
# Phase 3: Skills
# ──────────────────────────────────────
echo "▸ Phase 3: Installing skills..."

for skill_dir in "$PACKAGE_DIR"/core/skills/*/; do
    skill_name=$(basename "$skill_dir")
    target="$WORKSPACE/skills/$skill_name"
    
    if [ -d "$target" ] && [ "$FORCE" = false ]; then
        echo "  · $skill_name already installed, skipping (use --force to overwrite)"
    else
        cp -r "$skill_dir" "$target"
        echo "  ✓ $skill_name"
    fi
done

echo "  ✓ Skills installed"

# ──────────────────────────────────────
# Phase 4: Scripts
# ──────────────────────────────────────
echo "▸ Phase 4: Installing helper scripts..."

mkdir -p "$WORKSPACE/scripts"
for script in "$PACKAGE_DIR"/core/scripts/*; do
    filename=$(basename "$script")
    target="$WORKSPACE/scripts/$filename"
    
    if [ -f "$target" ] && [ "$FORCE" = false ]; then
        echo "  · $filename already exists, skipping (use --force to overwrite)"
    else
        cp "$script" "$target"
        chmod +x "$target"
        echo "  ✓ $filename"
    fi
done

# Copy tasks.sh from db/sqlite/scripts
if [ ! -f "$WORKSPACE/scripts/tasks.sh" ] || [ "$FORCE" = true ]; then
    cp "$PACKAGE_DIR/db/sqlite/scripts/tasks.sh" "$WORKSPACE/scripts/tasks.sh"
    chmod +x "$WORKSPACE/scripts/tasks.sh"
    echo "  ✓ tasks.sh (SQLite version)"
fi

echo "  ✓ Scripts installed"

# ──────────────────────────────────────
# Phase 5: Databases (SQLite)
# ──────────────────────────────────────
echo "▸ Phase 5: Initializing databases..."

bash "$PACKAGE_DIR/db/sqlite/init-databases.sh"

echo "  ✓ Databases ready"

# ──────────────────────────────────────
# Phase 6: Second Brain
# ──────────────────────────────────────
echo "▸ Phase 6: Setting up second brain..."

for template in "$PACKAGE_DIR"/core/second-brain/*-template.md; do
    filename=$(basename "$template" | sed 's/-template//')
    target="$WORKSPACE/second-brain/$filename"
    
    if [ -f "$target" ] && [ "$FORCE" = false ]; then
        echo "  · $filename already exists, skipping (use --force to overwrite)"
    else
        cp "$template" "$target"
        echo "  ✓ $filename"
    fi
done

# Copy non-template second-brain files
for file in "$PACKAGE_DIR"/core/second-brain/*.md; do
    filename=$(basename "$file")
    [[ "$filename" == *-template.md ]] && continue
    target="$WORKSPACE/second-brain/$filename"
    if [ ! -f "$target" ] || [ "$FORCE" = true ]; then
        cp "$file" "$target"
        echo "  ✓ $filename"
    fi
done

echo "  ✓ Second brain ready"

# ──────────────────────────────────────
# Phase 7: Executive Dashboard
# ──────────────────────────────────────
echo "▸ Phase 7: Installing Executive Dashboard..."

DASHBOARD_SRC="$PACKAGE_DIR/executive-dashboard/local"
DASHBOARD_DEST="$WORKSPACE/executive-dashboard"

if [ -d "$DASHBOARD_DEST/src" ] && [ "$FORCE" = false ]; then
    echo "  · Executive Dashboard already installed, skipping (use --force to overwrite)"
elif [ -d "$DASHBOARD_SRC/src" ]; then
    mkdir -p "$DASHBOARD_DEST"
    # Copy source (exclude node_modules and .next build artifacts)
    rsync -a --exclude='node_modules' --exclude='.next' "$DASHBOARD_SRC/" "$DASHBOARD_DEST/"
    echo "  ✓ Dashboard source copied"
    
    # Install dependencies and build
    if [ -f "$DASHBOARD_DEST/package.json" ]; then
        cd "$DASHBOARD_DEST"
        echo "  → Installing dependencies (this may take a minute)..."
        npm install --production=false 2>&1 | tail -3
        echo "  ✓ Dependencies installed"
        echo "  → Building..."
        npm run build 2>&1 | tail -3
        echo "  ✓ Build complete"
        cd "$SCRIPT_DIR"
    fi
else
    echo "  ⚠ Dashboard source not found in package, skipping"
fi

echo "  ✓ Executive Dashboard ready"

# ──────────────────────────────────────
# Summary
# ──────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════"
echo "  ✅ Installation Complete (Version A)"
echo "═══════════════════════════════════════════"
echo ""
echo "Next steps:"
echo "  1. Run generate-config.sh with intake-values.json"
echo "     to replace [PLACEHOLDER] tokens in workspace files"
echo "  2. Set up integrations (Google OAuth, channel adapter, etc.)"
echo "  3. Register cron jobs (automated via register-crons.sh in deploy-client.sh)"
echo "  4. Set up Executive Dashboard systemd service:"
echo "     bash $SCRIPT_DIR/setup-dashboard.sh"
echo ""
echo "All files use [PLACEHOLDER] tokens that generate-config.sh"
echo "will replace with values from the intake form."
echo ""
