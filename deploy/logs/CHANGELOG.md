# Template & Script Changelog

Changes to the shared EA agent template and deployment scripts that affect all future deployments.

---

## 2026-03-21

### `deploy/deploy-client.sh`
- **Switched web search from Brave to Gemini** — replaced `BRAVE_API_KEY` block with `GEMINI_API_KEY`. Now sets `tools.web.search.provider: "google"` and configures `plugins.entries.google.config.webSearch` with API key + `gemini-2.5-flash` model. Easier for clients already on Google Workspace.
- **Added QMD pre-flight check** — validates QMD is installed at `~/.local/lib/qmd-node24` before deployment starts. Prints install instructions on failure. Prevents the `spawn qmd ENOENT` runtime error discovered during 2026-03-16 Silas Kim deploy.
- **Fixed header comment** — updated from "Tailscale Funnel + Auth.js" to "Caddy reverse proxy + email/password auth" to reflect actual architecture.

### `deploy/config-defaults-features.json`
- **Added `tools.web.search.provider: "google"`** — sets Gemini as the default web search provider for all new deployments.

### `deploy/onboarding-intake.json`
- **Replaced `BRAVE_API_KEY` with `GEMINI_API_KEY`** — updated label and note to reference Google Workspace and aistudio.google.com.

### `deploy/DEPLOYMENT-PLAYBOOK.md`
- **Added QMD installation to one-time VPS setup (section 2.2)** — documents `docker run` command that compiles QMD inside the container image for correct Node ABI. Previously discovered ad-hoc during deployment.
- **Fixed dashboard domain references** — standardized from `vps1.dashboard.atlasassistants.com` to `atlas-dashboards.com` (matching production Caddy config).
- **Updated all Brave references to Gemini** across intake field tables, Phase 3 description, and config key documentation.

### `CLAUDE.md`
- **Fixed heartbeat documentation** — was incorrectly documented as `"0m"` (disabled), actual config is `"30m"`.
- **Updated search key reference** — `BRAVE_API_KEY` → `GEMINI_API_KEY` with correct config path.

### `.gitignore`
- **Broadened intake file pattern** — `intake-values.json` → `*intake*.json` (with exception for `deploy/onboarding-intake.json` schema). Prevents accidental commit of client intake files with credentials (e.g., `my-client-intake.json` containing Slack tokens).
- **Added SQLite temp files** — `*.db-journal`, `*.db-wal`.
- **Added credential file patterns** — `google-credentials.json`, `google-tokens.json`.

### `examples/intake-values-example.json`
- **Replaced `BRAVE_API_KEY` with `GEMINI_API_KEY`**.

### `VERSION.md`
- **Bumped to 1.3.0-alpha** with changelog covering all changes in this release.

---

## 2026-03-17

### `deploy/deploy-client.sh`
- **Security fix: bound Docker ports to `127.0.0.1`** — gateway and bridge ports were previously bound to `0.0.0.0`, exposing them to the public internet. Docker's `-p` port publishing bypasses UFW/iptables, so host firewall rules had no effect. Ports are now `127.0.0.1:HOST:CONTAINER` and only reachable via Tailscale or localhost (Caddy reverse proxy). Discoverable by Shodan before this fix.
- **Added `cap_drop` and `no-new-privileges` to gateway service** — drops NET_RAW and NET_ADMIN capabilities and prevents privilege escalation, matching the hardening already on the CLI service.

### `deploy/DEPLOYMENT-PLAYBOOK.md`
- **Added Docker/UFW bypass warning** to Phase 2 firewall section — documents that Docker's iptables rules bypass UFW and all port bindings must use `127.0.0.1`.
- **Added security note to Appendix D (Port Allocation)** — documents localhost-only binding requirement.

### `CLAUDE.md`
- **Added Docker port binding security note** to Firewall section.

### Existing client deployments patched
- `silas-kim-zen`, `zion-kim-atlas`, `russel-jesus-nyx` — docker-compose.yml updated and containers restarted with localhost-only port bindings + gateway hardening.

---

## 2026-03-16

### `deploy/config-defaults-features.json`
- **Added `memory.backend: "qmd"`** — explicitly enables QMD as the memory backend for hybrid search (vector + BM25 + reranking). Previously unset, so QMD may not have been active on Docker deployments even when `memorySearch` was configured.
- **Added `memorySearch.extraPaths: ["brain/"]`** — enables QMD indexing of the brain/ knowledge vault. Without this, semantic search only covers memory/ and sessions/, leaving the entire knowledge vault invisible.
- **Added `compaction.postCompactionSections`** — preserves 5 critical AGENTS.md sections (The 10 Rules, Commands, Multi-User Roles, Context & Session Management, Daily Operations Group DM) across context compaction. Previously, agents lost their operating rules after compaction.
- **Added custom `compaction.memoryFlush` prompts** — instructs agents to run a full AGENTS.md checkpoint (promotion gate, session log, task board, project state, MEMORY.md) before context is compressed. Previously only had `enabled: true` with no behavioral instructions.
- **Added `command-logger` hook** — enables command logging for audit trail.

### `deploy/deploy-client.sh`
- **Added QMD volume mount** to docker-compose template. Mounts `${QMD_PATH}:/opt/qmd:ro` into the gateway container with PATH extension so the `qmd` binary is available. QMD must be pre-installed on the VPS at `~/.local/lib/qmd-node24` (compiled for the container's Node version).
- **Added `QMD_PATH`** to generated `.env` file for per-client override.

### `core/cron/cron-manifest.json`
- **Fixed `knowledge-audit` session type** from `isolated` to `main`. Isolated sessions cannot use `systemEvent` payloads — OpenClaw requires `--message` (agentTurn) for isolated jobs. Knowledge-audit uses relay delivery through main session and `lightContext: false`, so `main` is the correct session type.

### `deploy/generate-config.sh`
- **Fixed `register-crons.sh` clearing logic** — replaced `jq` (not available in OpenClaw Docker container) with a `node` one-liner for parsing `openclaw cron list --json`. Previously, the clearing step failed silently due to `2>/dev/null || true`, causing duplicate cron jobs to accumulate on re-runs.
- **Fixed JSON path** for cron list parsing — `openclaw cron list --json` returns `{"jobs": [...]}`, not a bare array. Updated both the clearing logic and the fallback default.

---

## 2026-03-12

### `deploy/generate-config.sh`
- **Added Phase 1c: Skill file token replacement.** Replaces 8 token types (`[EXECUTIVE_FIRST_NAME]`, `[WORKSPACE_ROOT]`, `[AGENT_NAME]`, `[CLIENT_TZ_ABBREV]`, `[EA_FIRST_NAME]`, `[GROUP_DM_CHANNEL_ID]`, `[PRIMARY_CHANNEL]`, `[CLIENT_TIMEZONE]`) in `skills/*/SKILL.md` files. Previously, Phase 1 explicitly skipped skill files with no alternate phase to handle them — all skill files deployed with raw placeholder tokens.
- **DM-first cron delivery.** Cron session keys and targets now always use `EXECUTIVE_CHANNEL_ID` with `dm:` session type. Previously required `GROUP_DM_CHANNEL_ID` which was rarely set in the intake, resulting in empty targets. Group DM delivery is now a manual post-deploy upgrade.
- **Warning on missing EXECUTIVE_CHANNEL_ID.** Prints a clear warning if the intake is missing this field, instead of silently generating broken cron commands.
- **Added alias mapping:** `ATLAS_SUPPORT_USER_ID` (intake) now maps to `[ATLAS_SUPPORT_CHANNEL_ID]` (template token). Previously, intakes using the wrong key name would silently skip this token, leaving `[ATLAS_SUPPORT_CHANNEL_ID]` unreplaced in AGENTS.md and ATLAS.md.

### `deploy/DEPLOYMENT-PLAYBOOK.md` (v3.4 → v3.5)
- **Phase 4.3 simplified** to DM-first flow: only `EXECUTIVE_CHANNEL_ID` required at deploy time. Group DM documented as optional post-deploy upgrade.
- **Removed `GROUP_DM_CHANNEL_ID`** from intake field tables, checklists, and admin-fills references.
- **Added Decision Log #15:** DM-first delivery rationale.

### `deploy/setup-dashboard.sh`
- **Added `AUTH_TRUST_HOST=true`** to systemd service Environment. Auth.js v5 behind a Caddy reverse proxy rejects requests as "UntrustedHost" without this. Previously required manual post-deploy fix.

### `deploy/deploy-client.sh`
- **Client directory naming changed** from `<agent-name>` to `<client-first>-<client-last>-<agent-name>` (e.g., `silas-kim-zen` instead of `zen`). Prevents collisions if multiple clients use the same agent name.

### `CLAUDE.md`
- Updated client directory path references from `~/clients/<agent-name>/` to `~/clients/<client-first>-<client-last>-<agent-name>/`.
