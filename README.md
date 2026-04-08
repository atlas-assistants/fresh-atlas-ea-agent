# Atlas EA Agent

**AI Executive Assistant — by Atlas Assistants**

A complete AI Executive Assistant that protects your executive's time, drives execution, and keeps nothing falling through the cracks. Built on [OpenClaw](https://openclaw.ai).

**Architecture: v2** — markdown-first workspace with brain/ knowledge vault and memory/ working memory.

---

## What's Included

- **9 automated skills** — SOD/EOD reports, inbox triage, meeting prep & debrief, weekly review, knowledge audit + Atlas health check & security audit (ops)
- **Task management** — SQLite-backed task board with status workflow
- **Knowledge vault** (`brain/`) — Obsidian-style reference docs, project plans, reports, meeting debriefs (indexed by QMD)
- **Working memory** (`memory/`) — daily logs, decisions, patterns, corrections, people files
- **Executive Dashboard** — Next.js dashboard with goals, tasks, brain CRUD, meeting debriefs, reports
- **Deploy scripts** — intake form, config generation, cron manifest, dashboard setup

## Quick Start

```bash
# 1. Install (after OpenClaw is running)
bash deploy/install-a.sh

# 2. Personalize with client data
bash deploy/generate-config.sh intake-values.json

# 3. Set up dashboard access (systemd + Caddy + SQLite password auth)
bash deploy/setup-dashboard.sh
```

## Deploy Scripts

| Script / File | Purpose |
|---------------|---------|
| `install-a.sh` | Install template — workspace, skills, brain/ scaffold, memory/ scaffold, cron-manifest, DBs, dashboard |
| `generate-config.sh` | Personalize — replaces `[PLACEHOLDER]` tokens, generates `register-crons.sh` from cron-manifest.json |
| `setup-dashboard.sh` | Expose dashboard — systemd service, Caddy reverse proxy, SQLite password auth |
| `deploy-client.sh` | Full Docker orchestration — intake form in, working agent out |
| `config-defaults-security.json` | Security baseline — deny list, browser sandbox, DM scope |
| `config-defaults-features.json` | Feature defaults — QMD memory search (with brain/ extraPaths), compaction, web tools, hooks |

## Package Structure

```
atlas-ea-agent/
├── CLAUDE.md                   # Developer guide
├── README.md                   # This file
├── VERSION.md                  # Version + changelog
├── core/
│   ├── workspace/              # 7 identity templates (SOUL, AGENTS, USER, MEMORY, IDENTITY, TOOLS, HEARTBEAT)
│   ├── skills/                 # 9 skills (7 client-facing + 2 ops, each with SKILL.md + skill.json)
│   ├── scripts/                # Helper scripts (google-api, fathom, tasks)
│   ├── brain/                  # Knowledge vault templates
│   │   ├── index-template.md   #   Brain routing doc
│   │   ├── knowledge/          #   9 reference doc templates (company, ea, security, workflows, etc.)
│   │   └── projects/           #   Project routing template
│   ├── memory/                 # Working memory scaffold
│   │   ├── decisions.md        #   Key decisions
│   │   ├── patterns.md         #   Confirmed workflows
│   │   ├── corrections.md      #   Mistakes + fixes
│   │   └── people/             #   One file per person (populated at runtime)
│   └── cron/
│       └── cron-manifest.json  # Central schedule definition for all 9 skills
├── db/sqlite/
│   ├── schemas/                # tasks.sql + auth.sql (only 2 databases in v2)
│   └── scripts/                # tasks.sh CLI
├── deploy/
│   ├── install-a.sh            # Template installer (7 phases)
│   ├── generate-config.sh      # Config generator (intake → personalized files)
│   ├── setup-dashboard.sh      # Dashboard access setup
│   ├── deploy-client.sh        # Full Docker orchestration (10 phases)
│   ├── config-defaults-*.json  # Production config defaults (security + features)
│   ├── DEPLOYMENT-PLAYBOOK.md  # Full deployment guide (internal)
│   └── SKILL-CATALOG.md        # Skill reference + integration matrix
├── executive-dashboard/
│   └── local/                  # Executive Dashboard source (Next.js 16)
├── docs/                       # Permission tier system, post-deploy checklist
└── examples/
    └── intake-values-example.json
```

## Skill Catalog

### Client-Facing (7)

| Skill | Session | Schedule | lightContext |
|-------|---------|----------|-------------|
| Start of Day Report | Main | Weekday 7am | No |
| End of Day Report | Main | Mon-Thu 4pm | No |
| Weekly Review | Main | Friday 4pm | No |
| Inbox Triage | Isolated | 2x daily | **Yes** |
| Meeting Prep | Main | Weekday 3pm | No |
| Meeting Debrief | Main | Every 15min | No |
| Knowledge Audit | Main | Friday 5pm | No |

### Ops — Atlas Team Only (2)

| Skill | Session | Schedule | lightContext |
|-------|---------|----------|-------------|
| Atlas Health Check | Isolated | Daily 6am | **Yes** |
| Security Audit | Isolated | Daily 5am | **Yes** |

All schedules from `core/cron/cron-manifest.json`. Client schedule overrides via intake form.

## Channel Support

The template is channel-agnostic. Supported adapters:

| Channel | Status |
|---------|--------|
| Slack | Recommended — full support |
| Telegram | Supported |
| WhatsApp | Supported |
| Discord | Supported |

Set `PRIMARY_CHANNEL` in `intake-values.json` — all skills and cron jobs adapt automatically.

## Docs

- [Deployment Playbook](deploy/DEPLOYMENT-PLAYBOOK.md) — full deployment guide (internal)
- [Skill Catalog](deploy/SKILL-CATALOG.md) — skill reference + integration matrix
- [Post-Deploy Checklist](docs/admin/post-deploy-checklist-reference.md) — verification checklist
- [Token Reference](core/workspace/TOKENS.md) — placeholder tokens used in templates

---

*Built by Atlas Assistants. Powered by OpenClaw.*
# fresh-atlas-ea-agent
