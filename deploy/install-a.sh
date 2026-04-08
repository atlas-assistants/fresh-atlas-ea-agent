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

mkdir -p "$WORKSPACE"/{memory/{archive,people},brain/{knowledge,projects,reports/{daily,weekly},meetings/{prep,debriefs},archive},db,scripts,skills,reports,security-logs,config}

echo "  ✓ Directories created"

# ──────────────────────────────────────
# Phase 2: Workspace Files (templates)
# ──────────────────────────────────────
echo "▸ Phase 2: Copying workspace templates..."

# Bootstrap templates (AGENTS, SOUL, USER, MEMORY, IDENTITY, TOOLS, HEARTBEAT) → workspace root
for template in "$PACKAGE_DIR"/core/workspace/*-template.md; do
    filename=$(basename "$template" | sed 's/-template//')
    target="$WORKSPACE/$filename"

    if [ -f "$target" ] && [ "$FORCE" = false ]; then
        echo "  · $filename already exists, skipping (use --force to overwrite)"
    else
        cp "$template" "$target"
        echo "  ✓ $filename"
    fi
done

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

# Create ./tasks wrapper at workspace root
if [ ! -f "$WORKSPACE/tasks" ] || [ "$FORCE" = true ]; then
    cat > "$WORKSPACE/tasks" <<'TASKS_WRAPPER'
#!/usr/bin/env bash
exec "$(dirname "$0")/scripts/tasks.sh" "$@"
TASKS_WRAPPER
    chmod +x "$WORKSPACE/tasks"
    echo "  ✓ tasks wrapper (workspace root)"
fi

echo "  ✓ Scripts installed"

# ──────────────────────────────────────
# Phase 5: Databases (SQLite)
# ──────────────────────────────────────
echo "▸ Phase 5: Initializing databases..."

bash "$PACKAGE_DIR/db/sqlite/init-databases.sh"

echo "  ✓ Databases ready"

# ──────────────────────────────────────
# Phase 6: Brain (knowledge vault) + Memory scaffold
# ──────────────────────────────────────
echo "▸ Phase 6: Setting up brain and memory scaffold..."

# 6a: Copy brain/ templates
# brain/index-template.md → brain/index.md
BRAIN_INDEX_SRC="$PACKAGE_DIR/core/brain/index-template.md"
BRAIN_INDEX_DST="$WORKSPACE/brain/index.md"
if [ -f "$BRAIN_INDEX_SRC" ]; then
    if [ -f "$BRAIN_INDEX_DST" ] && [ "$FORCE" = false ]; then
        echo "  · brain/index.md already exists, skipping"
    else
        cp "$BRAIN_INDEX_SRC" "$BRAIN_INDEX_DST"
        echo "  ✓ brain/index.md"
    fi
fi

# brain/knowledge/ templates (strip -template suffix)
for template in "$PACKAGE_DIR"/core/brain/knowledge/*-template.md; do
    [ -f "$template" ] || continue
    filename=$(basename "$template" | sed 's/-template//')
    target="$WORKSPACE/brain/knowledge/$filename"

    if [ -f "$target" ] && [ "$FORCE" = false ]; then
        echo "  · brain/knowledge/$filename already exists, skipping"
    else
        cp "$template" "$target"
        echo "  ✓ brain/knowledge/$filename"
    fi
done

# brain/knowledge/ non-template files (e.g., task-management-protocol.md)
for file in "$PACKAGE_DIR"/core/brain/knowledge/*.md; do
    [ -f "$file" ] || continue
    filename=$(basename "$file")
    [[ "$filename" == *-template.md ]] && continue
    target="$WORKSPACE/brain/knowledge/$filename"
    if [ ! -f "$target" ] || [ "$FORCE" = true ]; then
        cp "$file" "$target"
        echo "  ✓ brain/knowledge/$filename"
    fi
done

# brain/projects/projects-template.md → brain/projects/projects.md
PROJ_SRC="$PACKAGE_DIR/core/brain/projects/projects-template.md"
PROJ_DST="$WORKSPACE/brain/projects/projects.md"
if [ -f "$PROJ_SRC" ]; then
    if [ -f "$PROJ_DST" ] && [ "$FORCE" = false ]; then
        echo "  · brain/projects/projects.md already exists, skipping"
    else
        cp "$PROJ_SRC" "$PROJ_DST"
        echo "  ✓ brain/projects/projects.md"
    fi
fi

# brain/projects/onboarding/ — pre-built onboarding project
ONBOARD_SRC="$PACKAGE_DIR/core/brain/projects/onboarding"
ONBOARD_DST="$WORKSPACE/brain/projects/onboarding"
if [ -d "$ONBOARD_SRC" ]; then
    if [ -d "$ONBOARD_DST" ] && [ "$FORCE" = false ]; then
        echo "  · brain/projects/onboarding/ already exists, skipping"
    else
        mkdir -p "$ONBOARD_DST"
        cp "$ONBOARD_SRC"/*.md "$ONBOARD_DST/"
        echo "  ✓ brain/projects/onboarding/ (plan.md + state.md)"
    fi
fi

echo "  ✓ Brain knowledge vault ready"

# 6b: Copy memory/ scaffold files (decisions.md, patterns.md, corrections.md, people/)
for memfile in decisions.md patterns.md corrections.md; do
    memsrc="$PACKAGE_DIR/core/memory/$memfile"
    memdst="$WORKSPACE/memory/$memfile"
    if [ -f "$memsrc" ]; then
        if [ -f "$memdst" ] && [ "$FORCE" = false ]; then
            echo "  · memory/$memfile already exists, skipping"
        else
            cp "$memsrc" "$memdst"
            echo "  ✓ memory/$memfile"
        fi
    fi
done

# Ensure memory/people/ directory exists (already created in Phase 1, but confirm)
mkdir -p "$WORKSPACE/memory/people"
echo "  ✓ memory/people/ directory ready"

echo "  ✓ Memory scaffold ready"

# 6c: Copy cron-manifest.json if it exists
CRON_MANIFEST_SRC="$PACKAGE_DIR/core/cron/cron-manifest.json"
CRON_MANIFEST_DST="$WORKSPACE/cron-manifest.json"
if [ -f "$CRON_MANIFEST_SRC" ]; then
    if [ -f "$CRON_MANIFEST_DST" ] && [ "$FORCE" = false ]; then
        echo "  · cron-manifest.json already exists, skipping"
    else
        cp "$CRON_MANIFEST_SRC" "$CRON_MANIFEST_DST"
        echo "  ✓ cron-manifest.json"
    fi
fi

# 6d: Copy config templates (mcporter.json for MCP servers)
for config_template in "$PACKAGE_DIR"/core/config/*-template.json; do
    [ -f "$config_template" ] || continue
    filename=$(basename "$config_template" | sed 's/-template//')
    target="$WORKSPACE/config/$filename"

    if [ -f "$target" ] && [ "$FORCE" = false ]; then
        echo "  · config/$filename already exists, skipping"
    else
        cp "$config_template" "$target"
        echo "  ✓ config/$filename"
    fi
done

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
