# Atlas EA Agent — Version

**Package:** atlas-ea-agent
**Version:** 1.1.0-alpha
**Updated:** 2026-03-04
**Tier:** AI Executive Assistant (Tier 1)

## Changelog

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
- Mission Control: local Next.js dashboard included
