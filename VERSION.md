# Atlas EA Agent — Version

**Package:** atlas-ea-agent
**Version:** 1.3.0-alpha
**Updated:** 2026-03-21
**Tier:** AI Executive Assistant (Tier 1)

## Changelog

### 1.3.0-alpha (2026-03-21)
- **Switched web search from Brave to Gemini** — uses Google Search grounding via `plugins.entries.google` config. Easier for clients already on Google Workspace (no separate Brave subscription needed). Updated deploy script, intake form, feature defaults, playbook, and CLAUDE.md.
- **Added QMD pre-flight check** to `deploy-client.sh` — validates QMD is installed at `~/.local/lib/qmd-node24` before starting deployment. Prints install instructions if missing.
- **Added QMD installation to VPS setup docs** — `DEPLOYMENT-PLAYBOOK.md` section 2.2 now includes QMD install step (compiled inside container image for correct Node ABI).
- **Hardened `.gitignore`** — broadened intake file pattern (`*intake*.json`), added SQLite temp files (`*.db-journal`, `*.db-wal`), added credential file patterns (`google-credentials.json`, `google-tokens.json`).
- **Fixed domain references** — standardized all dashboard domain references to `atlas-dashboards.com` (was inconsistently `vps1.dashboard.atlasassistants.com` in playbook).
- **Fixed heartbeat docs** — CLAUDE.md incorrectly stated heartbeat was disabled (`0m`), actual config is `30m`.
- **Fixed deploy script header** — updated comment from "Tailscale Funnel + Auth.js" to "Caddy reverse proxy + email/password auth".

### 1.2.0-alpha (2026-03-04)
- **Three-path deployment model**
  - **Path 1: Full-Service** — Atlas handles everything (current standard). Context via discovery call, existing EA second brain docs, or future web intake form. Atlas Ops runs `generate-config.sh` with pre-filled `intake-values.json`. Phases: 0 → 1 → 2 → 3A → 4 → 5 → 6 → 7.
  - **Path 2: Hybrid** — Atlas deploys infrastructure, client personalizes via onboarding wizard. Phase 0 (discovery call) skipped. Phase 3 split: install-only (3B) runs first, wizard (Phase 3.5) runs after integrations. Phases: 1 → 2 → 3B → 4 → 3.5 → 5 → 6 → 7.
  - **Path 3: DIY** — Documented for future self-serve tier. Client follows RUNBOOK independently, wizard handles config. Not actively offered.
- **deploy/DEPLOYMENT-PLAYBOOK.md:**
  - Added "Deployment Paths" section after Quick Reference table
  - Added "Context Extraction Sources" subsection under Path 1 (discovery call, existing EA second brain, future web intake form)
  - Updated Quick Reference table with "Path" column
  - Added path callout to Phase 0: "Path 1 only"
  - Split Phase 3 into 3A (Full config, Path 1) and 3B (Install only, Path 2)
  - Added Phase 3.5: Onboarding Wizard (Path 2 only)
  - Updated Appendix B Decision Log with three-path decision rationale (entry #8)

### 1.1.0-alpha (2026-03-04)
- **Architecture: Group DM for interactive workflows**
  - All interactive workflows (SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief) now run in a Group DM session (executive + EA + agent) instead of separate channels
  - Pattern: Cron → main session (systemEvent) → sessions_send to group DM session → skill runs → posts via message tool → team reviews/confirms → updates
  - Three-lane model: Executive ↔ Agent DM (executive-only), EA ↔ Agent DM (EA-only), Group DM (together workflows)
- **cron-manifest.json:** Updated 5 jobs to group DM delivery pattern (SOD, EOD, Weekly Review, Meeting Debrief, Meeting Prep); changed meeting-prep schedule to 3pm MST for next-day prep; changed meeting-debrief to `*/30` (every 30 min); added `context-check` job (11am + 2pm MST); added `group_dm_note` and `config_requirements` top-level fields
- **core/skills/:** Updated 5 SKILL.md files (SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief) to reflect group DM delivery; fully templatized (no hardcoded names, paths, or channel IDs)
- **core/workspace/AGENTS-template.md:** Added "Daily Operations Group DM" section; updated Reports Log section to reference group DM
- **deploy/DEPLOYMENT-PLAYBOOK.md:** Added Group DM Setup section to Phase 4 (Integration Setup)

### 1.0.0-alpha (2026-03-03)
- Renamed from atlas-chief-of-staff-agent to atlas-ea-agent
- SOUL template: EA personality (operational, task-focused, protective)
- Skills: SOD, EOD, inbox triage, meeting prep, meeting debrief, weekly review, second brain update, security maintenance
- Cron configs: main session for planning (SOD/EOD/weekly), isolated for execution jobs
- Database: SQLite (Version A) with Supabase path planned (Version B)
- Executive Dashboard: local Next.js dashboard included
