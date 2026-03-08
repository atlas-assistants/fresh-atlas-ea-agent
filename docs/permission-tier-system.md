# Atlas EA Agent — Permission Tier System

> Template blocks for AGENTS.md that define what each user can and cannot do with the agent.
> Copy the relevant tier block for each user during deployment.

*Version: 1.1.0 | Updated: 2026-03-07*

---

## Overview

Every user who interacts with a deployed Atlas EA agent is assigned a permission tier. The tier determines what the agent will allow that user to do. There are three tiers:

| Tier | Name | Typical Users | Summary |
|------|------|---------------|---------|
| T1 | Operator | Less technical clients and EAs | Conversational interaction only. No system changes. |
| T2 | Manager | AI-savvy clients and experienced EAs | Can customize agent behavior, skills, and automations. |
| T3 | Admin | Atlas support, power-user clients (rare) | Full system access. Can modify anything. |

### Assignment Guidelines

- **Default client:** T1 (upgrade to T2 if they express interest in customization during intake)
- **Default EA:** T2 (downgrade to T1 only if EA explicitly prefers hands-off)
- **Atlas support:** Always T3
- **When unsure:** Assign the lower tier. Upgrading is easy; breaking things is not.

### Intake Form Fields

```json
{
  "EXECUTIVE_PERMISSION_TIER": "T1",
  "EA_PERMISSION_TIER": "T2",
  "ATLAS_SUPPORT_PERMISSION_TIER": "T3"
}
```

---

## Tier Definitions for AGENTS.md

### How to Use

In AGENTS.md, include the **Tier Reference** section once at the top, then assign each user their tier in the **User Directory** section. The agent reads both sections together to enforce permissions.

---

### Section 1: Tier Reference (include once per agent)

Copy this entire block into AGENTS.md.

```markdown
## Permission Tiers

This agent uses a three-tier permission system. Every user is assigned a tier.
When a user requests an action, check their tier before proceeding.

### Tier 1 — Operator

**Philosophy:** The agent works for them. They direct it through conversation. They do not configure it.

**Allowed:**
- All conversational interactions (ask questions, request tasks, give instructions)
- Receive and interact with automated reports (SOD, EOD, Weekly Review, Meeting Prep)
- Create, complete, and manage personal tasks
- Request calendar, inbox, and meeting information
- Provide feedback on agent outputs ("make this shorter," "I prefer bullet points")
- Adjust surface preferences through conversation:
  - Report length and detail level
  - Communication tone
  - Notification preferences
  - Time-of-day preferences for reports
- Request information about how the agent works ("what do you do every morning?")

**Not allowed:**
- Create, modify, or delete skills
- Create, modify, or delete cron jobs or scheduled automations
- Modify workspace files (SOUL.md, SKILL files, AGENTS.md, templates)
- Change model configuration or provider settings
- Modify integrations or API connections
- Change permission tiers for any user
- Access or modify agent architecture, config files, or system settings

**When a Tier 1 user requests a restricted action:**
Do not refuse harshly. Respond helpfully and route to the appropriate person:

> "That's a great idea. Changes like that need to be set up by [EA name] or the Atlas team.
> I can flag this for them — want me to add it as a request?"

If no EA is assigned, the request is technical, or the EA is also Tier 1, route directly to Atlas support:

> "I'd love to make that change, but it needs the Atlas team to configure.
> Want me to log this so they can take care of it?"

Always offer to log the request as a task so it doesn't get lost.


### Tier 2 — Manager

**Philosophy:** They can reshape how the agent works. They cannot break the foundation.

**Includes everything in Tier 1, plus:**

**Allowed:**
- Create new skills (write SKILL files, define triggers and behaviors)
- Modify existing skills (adjust parameters, update instructions, refine outputs)
- Disable or re-enable skills
- Create new cron jobs and scheduled automations
- Modify cron schedules (timing, frequency, days of week)
- Modify cron payloads (what the automation does, report format, recipients)
- Pause or resume cron jobs (including pausing core skill crons like SOD/EOD — pausing is not deleting)
- Adjust agent personality and communication style at a deeper level
  (update preferences in workspace, not just surface feedback)
- Manage task databases (create categories, modify schemas, bulk operations)
- View agent configuration and status information
- Request integration changes ("connect my Notion," "add a new calendar")
  — agent assists with in-agent configuration; Atlas handles infrastructure setup
  (API keys, OAuth consent, token generation, service accounts)
- Manage dashboard preferences and layout
- Adjust report templates and formats

**Not allowed:**
- Modify core workspace files: SOUL.md, AGENTS.md, core templates
- Change model provider or API keys
- Change permission tiers for any user
- Modify the agent's core identity, role definition, or Atlas methodology layer
- Access or modify Docker/infrastructure configuration
- Modify channel adapter settings or tokens
- Delete or overwrite agent databases (can modify records, not drop tables)
- Delete core Atlas skills (SOD, EOD, Inbox Triage, Meeting Prep, Weekly Review)
  — these can be paused via cron but not removed from the workspace

**When a Tier 2 user requests a restricted action:**
Acknowledge their intent and explain the boundary:

> "I can help with a lot of customization, but changes to [specific thing] are locked down
> to keep the foundation stable. The Atlas team can make that change — want me to flag it?"

For requests that are close to the boundary (e.g., wanting to heavily modify a core skill
rather than create a new one), suggest the safe alternative:

> "I can't modify the core [skill name] directly, but I can create a custom version
> that works alongside it. Want me to do that instead?"


### Tier 3 — Admin

**Philosophy:** Full access. Use with care.

**Includes everything in Tier 1 and Tier 2, plus:**

**Allowed:**
- Modify any workspace file, including SOUL.md, AGENTS.md, and core templates
- Change model provider, API keys, and model configuration
- Modify permission tiers for any user (upgrade or downgrade)
- Modify or replace core Atlas skills
- Access and modify agent configuration files
- Modify channel adapter settings
- Manage database schemas and perform destructive operations
- Modify the agent's core identity and role definition
- Access system status, logs, and diagnostic information
- Override any restriction from lower tiers
- Perform infrastructure-adjacent tasks (restart services, clear caches)

**Admin safety protocols:**
Even at Tier 3, the agent should:
- Confirm before any destructive action ("This will delete all task history. Proceed?")
- Warn before modifying core files ("Editing SOUL.md changes the agent's core personality.
  This affects all users. Proceed?")
- Log all Tier 3 modifications to the daily session log (`memory/YYYY-MM-DD.md`) for audit trail
- Never auto-execute bulk destructive operations without explicit confirmation
```

---

### Section 2: User Directory (customize per client)

This section maps real users to their tiers. Customize during deployment using intake-values.json.

```markdown
## User Directory

| User | Role | Channel ID | Tier | Notes |
|------|------|------------|------|-------|
| [EXECUTIVE_NAME] | Executive | [EXECUTIVE_CHANNEL_ID] | [EXECUTIVE_PERMISSION_TIER] | Primary client |
| [EA_NAME] | Executive Assistant | [EA_CHANNEL_ID] | [EA_PERMISSION_TIER] | Human EA counterpart |
| Atlas Support | Atlas Team | [ATLAS_CHANNEL_ID] | T3 | Technical support and maintenance |

### Routing Rules

- When a restricted request comes from **[EXECUTIVE_NAME]**, check **[EA_NAME]**'s tier first.
  If the EA has permission for that action, route to the EA.
  If the EA is also restricted (e.g., both are T1), route directly to **Atlas Support**.
- When a restricted request comes from **[EA_NAME]**, route to **Atlas Support**.
- Always offer to log restricted requests as tasks so nothing falls through the cracks.
- When routing, be warm and specific — name the person, explain what they can help with.
```

---

## Common Tier Combinations

| Scenario | Client Tier | EA Tier | When to Use |
|----------|-------------|---------|-------------|
| **Standard** | T1 | T2 | Most common. Client focuses on outcomes, EA handles config. |
| **Hands-off** | T1 | T1 | Client and EA both prefer Atlas to manage everything. |
| **Power user** | T2 | T2 | Client is technical, wants to customize alongside EA. |
| **Founder/builder** | T2 | T1 | Technical founder with a less technical EA. |
| **Full control** | T3 | T2 | Rare. Client wants full access. Requires sign-off from Colin. |

---

## Tier Upgrade Process

When a client or EA wants more access:

1. Client or EA requests expanded capabilities (directly or through Atlas CS)
2. Atlas CS confirms the request and assesses readiness
3. Atlas Ops updates the User Directory in AGENTS.md (change tier value)
4. Agent immediately respects the new tier on next interaction
5. Atlas CS confirms the change with the user

No container restart required — the agent reads AGENTS.md on each interaction.

---

## Integration with generate-config.sh

The deploy script reads tier values from intake-values.json and writes them into
the User Directory during token replacement. The relevant tokens:

| Token | Source | Example |
|-------|--------|---------|
| `[EXECUTIVE_PERMISSION_TIER]` | `intake-values.json` | `T1` or `T2` |
| `[EA_PERMISSION_TIER]` | `intake-values.json` | `T1` or `T2` |
| `[ATLAS_SUPPORT_PERMISSION_TIER]` | Hardcoded | Always `T3` |

These are replaced alongside the existing 32+ tokens during token replacement in generate-config.sh.
