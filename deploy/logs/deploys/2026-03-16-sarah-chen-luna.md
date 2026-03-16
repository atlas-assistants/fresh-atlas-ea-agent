# Luna Test Deployment — 2026-03-16

## Client Info
- **Agent:** Luna
- **Executive:** Sarah Chen (CEO, Nexus Labs)
- **EA:** Lisa Park
- **Timezone:** America/Los_Angeles (PST)
- **Purpose:** v2 template test deploy (Phase 7.9)

## Deployment Info
- **Directory:** `/home/kai-openclaw/clients/sarah-chen-luna/`
- **Ports:** Gateway 19110, Bridge 19111, Dashboard 19112
- **Image:** `ghcr.io/openclaw/openclaw:latest`
- **Container:** `sarah-chen-luna-openclaw-gateway-1` (healthy)
- **Dashboard URL:** `https://luna.atlas-dashboards.com`
- **Dashboard users:** sarah@nexuslabs.dev (admin), lisa@nexuslabs.dev (viewer)

## Pipeline Results

| Phase | Result | Notes |
|-------|--------|-------|
| 1. Parse & Validate | Pass | Intake JSON parsed, directory name derived |
| 2. Docker Compose | Pass | Auto-assigned ports 19110-19112 |
| 3. Image & Bootstrap | Pass | Pulled latest, setup, config defaults applied |
| 4. Template Install | Pass | All 7 phases of install-a.sh completed |
| 5. Personalize | Pass | 32 primary tokens replaced, dashboard personalized, register-crons.sh generated |
| 6. Start Container | Pass | Healthy after ~50s |
| 7. Model Config | Skipped | Non-interactive (test deploy) |
| 8. Cron Registration | **Fixed** | See issues below |
| 9. Channel Setup | Skipped | No real Slack tokens (test deploy) |
| 10. Dashboard Setup | Pass | Auth seeded, Caddy config written, build succeeded, HTTP 200 |

## Issues Found & Fixed

### 1. Knowledge-audit cron registration failure (FIXED)
- **Problem:** `knowledge-audit` in cron-manifest.json was `session: "isolated"` + `payload_kind: "systemEvent"`. OpenClaw requires isolated sessions to use `--message` (agentTurn), not `--system-event`.
- **Fix:** Changed to `session: "main"` in cron-manifest.json. Knowledge-audit uses relay delivery through main session and `lightContext: false`, so main session is correct.
- **Files changed:** `core/cron/cron-manifest.json`

### 2. register-crons.sh clearing fails silently — no jq in container (FIXED)
- **Problem:** The clearing logic used `jq` to parse `openclaw cron list --json`, but `jq` is not installed in the OpenClaw Docker container. The `2>/dev/null || true` swallowed the error, so jobs accumulated on each re-run.
- **Fix:** Replaced `jq` with a `node` one-liner (Node.js is available in the container). Also fixed JSON path: output wraps jobs in `{"jobs": [...]}`, not a bare array.
- **Files changed:** `deploy/generate-config.sh` (clearing logic in register-crons.sh generation)

### 3. setup-dashboard.sh needs interactive input (KNOWN)
- Auth user creation requires terminal input (email/password). For automated deploys, users must be pre-seeded in auth.db or the script needs non-interactive flags.
- Not a blocker — this is by design for security (passwords shouldn't be in intake JSON).

## Verification Results

- **Structure:** All directories present (brain/, memory/, skills/, db/, scripts/, dashboard)
- **Identity files:** 7/7 present, all primary tokens replaced
- **Brain vault:** 10 knowledge files + index + projects routing
- **Memory scaffold:** decisions.md, patterns.md, corrections.md, people/
- **Skills:** 9/9 installed with SKILL.md + skill.json
- **Databases:** tasks.db (13 tables), auth.db (2 tables, 2 users)
- **Cron jobs:** 9 registered cleanly (no duplicates)
- **Dashboard:** Built, HTTP 200 on login, auth redirect working
- **Secondary tokens:** ~47 scaffold tokens remain in USER.md, company.md, team.md, ea.md — by design (filled during agent onboarding)

## Post-Deploy State
- Container running and healthy
- Crons registered and scheduled (no model configured, so they won't execute)
- Dashboard built but not running as systemd service (needs sudo)
- Caddy config written, needs `sudo systemctl reload caddy`
