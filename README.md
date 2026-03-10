# Atlas EA Agent

**AI Executive Assistant — by Atlas Assistants**

A complete AI Executive Assistant that protects your executive's time, drives execution, and keeps nothing falling through the cracks. Built on [OpenClaw](https://openclaw.ai).

---

## What's Included

- **8 automated skills** — SOD/EOD reports, inbox triage, meeting prep & debrief, weekly review + Atlas health check & security audit (ops)
- **Task management** — SQLite-backed task board with status workflow
- **Meeting intelligence** — auto-debrief from Fathom transcripts, people database
- **Memory system** — daily logs, long-term memory, learnings database
- **Executive Dashboard** — Next.js dashboard with goals, tasks, reports, calendar, alerts, Google OAuth
- **Deploy scripts** — intake form, config generation, dashboard access setup

## Quick Start

```bash
# 1. Install (after OpenClaw is running)
bash deploy/install-a.sh

# 2. Personalize with client data
bash deploy/generate-config.sh intake-values.json

# 3. Set up dashboard access (systemd + Tailscale Funnel + auth)
bash deploy/setup-dashboard.sh
```

## Deploy Scripts

| Script / File | Purpose |
|---------------|---------|
| `install-a.sh` | Install template — copies workspace, skills, scripts, DBs, dashboard source + build |
| `generate-config.sh` | Personalize — replaces `[PLACEHOLDER]` tokens with intake data, generates cron config |
| `setup-dashboard.sh` | Expose dashboard — systemd service, Caddy reverse proxy, Auth.js (Google OAuth) |
| `deploy-client.sh` | Full Docker orchestration — intake form in, working agent out |
| `config-defaults-security.json` | Security baseline — deny list, browser sandbox, DM scope |
| `config-defaults-features.json` | Feature defaults — memory search, compaction, heartbeat, web tools, hooks |

## Package Structure

```
atlas-ea-agent/
├── SKILL.md                    # Agent entry point + operating mode
├── README.md                   # This file
├── VERSION.md                  # Version + changelog
├── core/
│   ├── workspace/              # Template files (SOUL, USER, COMPANY, etc.)
│   ├── skills/                 # 8 automated skills (6 client-facing + 2 ops, each with SKILL.md + skill.json)
│   ├── scripts/                # Helper scripts (google-api, fathom, tasks)
│   └── second-brain/           # Second brain templates
├── db/
│   └── sqlite/                 # SQLite schemas + init scripts
├── deploy/
│   ├── install-a.sh            # Template installer
│   ├── generate-config.sh      # Config generator (intake → personalized files)
│   ├── setup-dashboard.sh      # Dashboard access setup
│   ├── onboarding-intake.json  # Intake form schema
│   ├── config-defaults-security.json   # Production security baseline
│   ├── config-defaults-features.json   # Production feature defaults
│   ├── DEPLOYMENT-PLAYBOOK.md  # Full deployment guide (internal)
│   └── SKILL-CATALOG.md        # Skill reference + integration matrix
├── executive-dashboard/
│   └── local/                  # Executive Dashboard source (Next.js)
└── examples/
    └── intake-values-example.json  # Example intake form
```

## Channel Support

The template is channel-agnostic. Supported adapters:

| Channel | Status |
|---------|--------|
| Slack | ✅ Recommended — full support |
| Telegram | ✅ Supported |
| WhatsApp | ✅ Supported |
| Discord | ✅ Supported |

Set `PRIMARY_CHANNEL` in `intake-values.json` — all skills and cron jobs adapt automatically.

## Docs

- [Deployment Playbook](deploy/DEPLOYMENT-PLAYBOOK.md) — full deployment guide (internal)
- [Skill Catalog](deploy/SKILL-CATALOG.md) — skill reference + integration matrix
- [Intake Form Schema](deploy/onboarding-intake.json) — what data is needed for deployment
- [Token Reference](core/workspace/TOKENS.md) — placeholder tokens used in templates

---

*Built by Atlas Assistants · Powered by OpenClaw*
