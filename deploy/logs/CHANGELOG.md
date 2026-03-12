# Template & Script Changelog

Changes to the shared EA agent template and deployment scripts that affect all future deployments.

---

## 2026-03-12

### `deploy/generate-config.sh`
- **Added alias mapping:** `ATLAS_SUPPORT_USER_ID` (intake) now maps to `[ATLAS_SUPPORT_CHANNEL_ID]` (template token). Previously, intakes using the wrong key name would silently skip this token, leaving `[ATLAS_SUPPORT_CHANNEL_ID]` unreplaced in AGENTS.md and ATLAS.md.

### `deploy/setup-dashboard.sh`
- **Added `AUTH_TRUST_HOST=true`** to systemd service Environment. Auth.js v5 behind a Caddy reverse proxy rejects requests as "UntrustedHost" without this. Previously required manual post-deploy fix.

### `deploy/deploy-client.sh`
- **Client directory naming changed** from `<agent-name>` to `<client-first>-<client-last>-<agent-name>` (e.g., `silas-kim-zen` instead of `zen`). Prevents collisions if multiple clients use the same agent name.

### `CLAUDE.md`
- Updated client directory path references from `~/clients/<agent-name>/` to `~/clients/<client-first>-<client-last>-<agent-name>/`.
