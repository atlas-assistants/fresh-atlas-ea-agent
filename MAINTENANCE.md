# EA Agent Package — Maintenance Notes

## Sync Rule

When updating the EA agent package (skills, cron patterns, architecture), **always update all of these together**:

| File | What to check |
|------|--------------|
| `core/skills/*/SKILL.md` | Skill logic, delivery targets, data sources |
| `core/skills/*/skill.json` | Job definitions, schedules, session types, delivery config |
| `deploy/onboarding-intake.json` | Intake fields match what skills/crons need |
| `core/workspace/ATLAS-template.md` | Atlas Support role, escalation rules, tokens |
| `deploy/generate-config.sh` | Cron generation reads skill.json files correctly |
| `deploy/DEPLOYMENT-PLAYBOOK.md` | Phases/steps reflect current architecture |
| `SKILL.md` (root) | Onboarding wizard asks for all needed inputs |
| `VERSION.md` | Version bump + changelog entry |

If you change one, check all the others. They must stay in sync.

## Architecture

Interactive workflows (SOD, EOD, Weekly Review, Meeting Prep, Meeting Debrief) run through a Group DM session:
- Cron → main session (systemEvent) → sessions_send → group DM session → skill reads + posts via message tool

Utility workflows (Inbox Triage, Security, Second Brain, KPI) run as isolated sessions.

## Template Tokens

All templates use `[PLACEHOLDER]` format. Full token list: `core/workspace/TOKENS.md`
