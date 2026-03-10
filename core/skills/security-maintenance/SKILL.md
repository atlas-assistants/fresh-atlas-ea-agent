---
name: security-maintenance
description: "Daily security and infrastructure health audit. Checks system updates, failed logins, disk/memory, services, firewall, Tailscale, open ports, dependency vulnerabilities, credential exposure, command injection risks, gateway auth, and injection attempts. Alerts Colin only when something needs attention. Monthly deep audit on the 1st."
---

# Security Maintenance

Daily automated security and infrastructure health check. Runs silently — only alerts Colin when something needs attention.

---

## Step 1 — Run All Checks

Run each check and collect results. Classify each as ✅ OK, ⚠️ Warning, or 🔴 Critical.

### 1a. System Updates

```bash
# Pending updates
apt list --upgradable 2>/dev/null | grep -v "Listing"
```

- ✅ No pending updates
- ⚠️ 1-5 pending non-security updates
- 🔴 Any security updates pending, or 10+ total pending

```bash
# Auto-upgrade status
cat /etc/apt/apt.conf.d/20auto-upgrades
# Verify both are "1"
```

- ✅ Both enabled
- 🔴 Either disabled

```bash
# Last unattended upgrade run
ls -la /var/log/unattended-upgrades/unattended-upgrades.log 2>/dev/null
tail -5 /var/log/unattended-upgrades/unattended-upgrades.log 2>/dev/null
```

### 1b. Failed Login Attempts

```bash
# SSH failed attempts in last 24h
journalctl -u ssh --no-pager -q --since "24 hours ago" 2>/dev/null | grep -i "failed\|invalid" | wc -l

# Unique IPs that failed
journalctl -u ssh --no-pager -q --since "24 hours ago" 2>/dev/null | grep -i "failed\|invalid" | grep -oP '\d+\.\d+\.\d+\.\d+' | sort -u
```

Note: Kai doesn't have sudo — if journalctl fails due to permissions, note it and suggest Colin run manually.

- ✅ 0 failed attempts
- ⚠️ 1-10 failed attempts (likely bots, SSH is Tailscale-only)
- 🔴 10+ failed attempts or attempts from Tailscale IPs (100.x.x.x or fd7a:...)

```bash
# Recent successful logins (look for unexpected)
last -10 2>/dev/null
```

- ✅ Only Colin's Tailscale IPs (100.81.191.119)
- 🔴 Unknown IPs or unexpected users

### 1c. Disk Usage

```bash
df -h / | tail -1
# Also check workspace size
du -sh /home/kai-openclaw/.openclaw/workspace/ 2>/dev/null
du -sh /home/kai-openclaw/.openclaw/workspace/db/ 2>/dev/null
```

- ✅ Under 70%
- ⚠️ 70-85%
- 🔴 Over 85%

### 1d. Memory

```bash
free -h | head -2
```

- ✅ Available > 2GB
- ⚠️ Available 1-2GB
- 🔴 Available < 1GB

### 1e. Services Health

Check all critical services are running:

```bash
systemctl is-active tailscaled
systemctl is-active ssh
systemctl is-active executive-dashboard
systemctl is-active unattended-upgrades
```

Also check OpenClaw gateway:
```bash
openclaw gateway status 2>/dev/null
```

- ✅ All services active
- 🔴 Any service inactive/failed

### 1f. Firewall & Ports

```bash
# Verify expected open ports only
ss -tlnp 2>/dev/null | grep LISTEN
```

**Expected ports:**
- `127.0.0.1:18789` — OpenClaw gateway (loopback ✅)
- `127.0.0.1:18791` — OpenClaw internal (loopback ✅)
- `127.0.0.1:18792` — OpenClaw internal (loopback ✅)
- `127.0.0.1:18800` — Chrome headless (loopback ✅)
- `0.0.0.0:18801` — Executive Dashboard (all interfaces — OK, UFW blocks non-Tailscale)
- `100.126.38.111:22` — SSH via Tailscale only ✅
- `100.126.38.111:*` — Tailscale ephemeral port ✅
- `127.0.0.54:53` / `127.0.0.53:53` — DNS resolver (loopback ✅)
- `*:3389` — RDP (should be Tailscale-only via UFW)

- ✅ Only expected ports open, all bound correctly
- 🔴 Unexpected port open, or service bound to 0.0.0.0 that shouldn't be

### 1g. Tailscale

```bash
tailscale status 2>/dev/null
```

- ✅ Connected, peers visible
- 🔴 Disconnected or no peers

### 1h. OpenClaw Version

```bash
openclaw --version 2>/dev/null
```

Compare against latest:
```bash
npm view openclaw version 2>/dev/null
```

- ✅ On latest version
- ⚠️ Update available (note version)
- For major updates: note only, don't recommend auto-update (Colin decides)

### 1i. Secrets File Permissions

```bash
ls -la ~/.openclaw/secrets/ 2>/dev/null
```

- ✅ All files chmod 600, owned by kai-openclaw
- 🔴 Any file world-readable or wrong owner

### 1j. Uptime & Load

```bash
uptime
```

- ✅ Load average < 2.0
- ⚠️ Load average 2.0-4.0
- 🔴 Load average > 4.0 or uptime suggests unexpected reboot

### 1k. Dependency Vulnerabilities (npm audit)

Check both OpenClaw and Executive Dashboard for known CVEs:

```bash
# OpenClaw
cd ~/.npm-global/lib/node_modules/openclaw && npm audit --production 2>/dev/null | tail -5

# Executive Dashboard
cd /home/kai-openclaw/.openclaw/workspace/projects/executive-dashboard && npm audit --production 2>/dev/null | tail -5
```

- ✅ 0 vulnerabilities
- ⚠️ Low/moderate vulnerabilities only
- 🔴 High or critical vulnerabilities found

If high/critical found, include the package name and CVE in the alert so Colin can assess.

### 1l. Credential Exposure Scan

Scan workspace files and logs for accidentally leaked secrets. Check for patterns matching known key formats:

```bash
cd /home/kai-openclaw/.openclaw/workspace

# Scan for Airtable keys (pat...)
grep -rl "patfLli\|pat[A-Za-z0-9]\{14\}\." --include="*.md" --include="*.log" --include="*.json" \
  memory/ reports/ meetings/prep/ inbox-triage/ security-logs/ 2>/dev/null | grep -v "node_modules"

# Scan for Anthropic keys (sk-ant-)
grep -rl "sk-ant-" --include="*.md" --include="*.log" --include="*.json" \
  memory/ reports/ meetings/prep/ inbox-triage/ security-logs/ 2>/dev/null | grep -v "node_modules"

# Scan for Google OAuth tokens (ya29.)
grep -rl "ya29\." --include="*.md" --include="*.log" --include="*.json" \
  memory/ reports/ meetings/prep/ inbox-triage/ security-logs/ 2>/dev/null | grep -v "node_modules"

# Scan for Zapier/generic API keys (long hex or base64 strings in context of "key" or "token")
grep -rlP "(api[_-]?key|token|secret|password)\s*[:=]\s*['\"]?[A-Za-z0-9_\-]{20,}" --include="*.md" --include="*.log" \
  memory/ reports/ meetings/prep/ inbox-triage/ security-logs/ 2>/dev/null | grep -v "node_modules"

# Scan session logs (OpenClaw may store these)
grep -rl "patfLli\|sk-ant-\|ya29\." ~/.openclaw/sessions/ 2>/dev/null | head -5
```

**Exclude from scan:**
- `~/.openclaw/secrets/` (that's where keys belong)
- `SECURITY.md` (documents patterns, not real keys)
- `node_modules/`
- `config/mcporter.json` (Zapier token lives there by design — but verify permissions)

```bash
# Verify mcporter config permissions
ls -la /home/kai-openclaw/.openclaw/workspace/config/mcporter.json 2>/dev/null
```

- ✅ No credentials found in logs/reports/memory files; mcporter.json has correct permissions
- 🔴 Credential found outside secrets directory — report exact file and line

If a leak is found:
1. Report the file path and which credential type
2. Do NOT include the credential value in the alert
3. Recommend: rotate the key + remove from the file

### 1m. Gateway Auth Status

Check whether the OpenClaw gateway is running with token authentication:

```bash
# Check openclaw.json for auth config
python3 -c "
import json
with open('/home/kai-openclaw/.openclaw/openclaw.json') as f:
    config = json.load(f)
auth = config.get('gateway', {}).get('auth', {})
print('Auth configured:', bool(auth))
print('Config:', json.dumps(auth, indent=2) if auth else 'none')
" 2>/dev/null
```

- ⚠️ No token auth configured (standing reminder — task #2 deferred)
- ✅ Token auth enabled

This is a known accepted risk. Log it as ⚠️ but don't alert Colin daily — only include in the **weekly summary** and **monthly audit** as a standing reminder.

### 1n. Injection Attempt Log Review

Check if any prompt injection attempts have been logged (per SECURITY.md protocol):

```bash
# Search daily logs for injection flags
grep -l "injection\|SECURITY ALERT\|injection attempt\|hijack" \
  /home/kai-openclaw/.openclaw/workspace/memory/$(date +%Y-%m)*.md 2>/dev/null

# Search recent session logs
grep -rl "injection\|SECURITY ALERT" \
  /home/kai-openclaw/.openclaw/workspace/memory/ 2>/dev/null | tail -5
```

- ✅ No injection attempts logged
- ⚠️ Injection attempt was logged — review details
- 🔴 Sophisticated or repeated injection attempts — escalate to Colin

If attempts are found, summarize: what was attempted, which channel/source, and whether it was successfully blocked.

### 1o. Shell Script Injection Audit

Audit workspace shell scripts for unsafe variable handling:

```bash
cd /home/kai-openclaw/.openclaw/workspace

# Find scripts that pass variables directly into commands without quoting
# Look for patterns like: curl ... $VAR (unquoted) or sqlite3 ... $VAR
grep -n '[^"]\$[A-Z_]\+[^"]\|`\$\|$(\$' scripts/*.sh 2>/dev/null | head -20

# Check for eval usage (dangerous)
grep -n 'eval ' scripts/*.sh 2>/dev/null

# Check for unquoted variables in SQL statements
grep -n "sqlite3.*\$[A-Z_]" scripts/*.sh 2>/dev/null | head -10
```

- ✅ All variables properly quoted, no eval usage
- ⚠️ Unquoted variables found (potential injection vector)
- 🔴 eval with external input, or SQL injection risk

This is a **weekly check only** (Fridays) — scripts don't change daily.

---

## Step 1p — Auto-Archive Done Tasks

Archive tasks that have been in done status for 7+ days. This keeps the board clean.

```bash
# Find tasks to archive
sqlite3 /home/kai-openclaw/.openclaw/workspace/db/tasks.db "SELECT id, title FROM tasks WHERE status='done' AND completed_at < datetime('now', '-7 days');"
```

If any tasks found, archive them:

```bash
sqlite3 /home/kai-openclaw/.openclaw/workspace/db/tasks.db "
  INSERT INTO activity_log (entity_type, entity_id, action, details, actor)
    SELECT 'task', id, 'status_changed', title || ': done -> archive (auto)', 'Kai'
    FROM tasks WHERE status='done' AND completed_at < datetime('now', '-7 days');
  UPDATE tasks SET status='archive' WHERE status='done' AND completed_at < datetime('now', '-7 days');
"
```

- ✅ 0 tasks archived (or N tasks auto-archived — note count in log)
- This is informational only — never alert for auto-archiving

---

## Step 2 — Assess Overall Status

Count results:
- **All Green** → no alert needed, log silently
- **Any Warning** → log + alert Colin in DM with summary
- **Any Critical** → log + alert Colin immediately with details and recommended action

**Severity priority:** Report highest severity first. If both warnings and criticals exist, lead with criticals.

---

## Step 3 — Log Results

Always write results to:
```
/home/kai-openclaw/.openclaw/workspace/security-logs/YYYY-MM-DD.md
```

Format:
```markdown
# Security Audit — YYYY-MM-DD HH:MM UTC

**Overall: ✅ ALL CLEAR** (or ⚠️ WARNINGS or 🔴 CRITICAL)

| Check | Status | Details |
|-------|--------|---------|
| System Updates | ✅ | No pending updates |
| Failed Logins | ✅ | 0 attempts |
| Disk Usage | ✅ | 10% used (9.5G/96G) |
| Memory | ✅ | 6.3G available |
| Services | ✅ | All 5 active |
| Firewall/Ports | ✅ | Expected ports only |
| Tailscale | ✅ | Connected |
| OpenClaw | ✅ | v2026.2.24 (latest) |
| Secrets Perms | ✅ | All 600, correct owner |
| Load | ✅ | 0.07 avg |
| npm audit | ✅ | 0 vulnerabilities |
| Credential Scan | ✅ | No leaks found |
| Gateway Auth | ⚠️ | No token auth (deferred) |
| Injection Log | ✅ | No attempts logged |
| Script Audit | ✅ | (Fridays only) |

**Notes:** [any additional observations]
```

---

## Step 4 — Alert (if needed)

**Delivery is handled automatically by OpenClaw's announce system.** Do NOT use the message tool. Instead, your final reply text becomes the alert that gets delivered to Colin's DM.

### Warning Alert
Your final reply should be:
```
⚠️ **Security Check** — [count] warnings

[bullet list of warnings with details]

Full log: security-logs/YYYY-MM-DD.md
```

### Critical Alert
Your final reply should be:
```
🔴 **Security Alert** — action needed

[details]

**Recommended action:**
[what Colin should do]

Full log: security-logs/YYYY-MM-DD.md
```

### All Clear
Reply with only: NO_REPLY
This suppresses delivery — Colin sees nothing on clean days.

---

## Step 5 — Weekly Summary (Fridays only)

On Fridays, run the full check set (including 1o Script Audit) and generate a weekly summary:

```markdown
## Weekly Security Summary — Week of YYYY-MM-DD

**Days audited:** 5/5
**Overall status:** ✅ Clean week (or summary of issues)

**Trends:**
- Disk usage: X% → Y% (▲/▼)
- Failed login attempts: total for week
- Updates applied: count
- Uptime: X days

**Dependency Health:**
- OpenClaw: [X vulnerabilities / clean]
- Executive Dashboard: [X vulnerabilities / clean]

**Standing Risks:**
- Gateway token auth: not configured (task #2 deferred)
- [any other accepted risks]

**Script Audit:**
- [results of shell script injection review]

**Recommendations:**
- [any patterns worth noting]
```

Your final reply should be the weekly summary (OpenClaw delivers it automatically to Colin's DM).

---

## Step 6 — Monthly Deep Audit (1st of each month)

On the 1st of the month, run everything above PLUS these additional deep checks:

### 6a. Full Credential Exposure Audit

Expand the daily credential scan to cover ALL workspace files, not just logs:

```bash
cd /home/kai-openclaw/.openclaw/workspace

# Deep scan entire workspace (excluding secrets dir and node_modules)
find . -type f \( -name "*.md" -o -name "*.json" -o -name "*.sh" -o -name "*.ts" -o -name "*.tsx" -o -name "*.js" -o -name "*.log" \) \
  ! -path "./projects/executive-dashboard/node_modules/*" \
  ! -path "./.openclaw/secrets/*" \
  -exec grep -l "patfLli\|sk-ant-\|ya29\.\|AIRTABLE\|fathom.*key" {} \; 2>/dev/null
```

### 6b. Unusual Access Pattern Review

```bash
# All unique login IPs this month
last -100 2>/dev/null | grep -oP '\d+\.\d+\.\d+\.\d+' | sort -u

# Any users other than kai-openclaw
last -100 2>/dev/null | awk '{print $1}' | sort -u

# Any logins outside normal hours (11pm-8am MST = 6am-3pm UTC)
last -100 2>/dev/null | grep -E " (0[6-9]|1[0-4]):" | head -10
```

- ✅ Only expected IPs and users, normal hours
- ⚠️ Logins at unusual hours (could be Colin working late — note it)
- 🔴 Unknown IPs or users

### 6c. Injection Attempt Summary

Review the full month of daily logs for any injection-related entries:

```bash
grep -c "injection\|SECURITY ALERT\|suspicious\|hijack\|override attempt" \
  /home/kai-openclaw/.openclaw/workspace/memory/$(date +%Y-%m)*.md 2>/dev/null
```

Summarize: total attempts, sources, patterns, whether any succeeded.

### 6d. Skills Supply Chain Review

List all installed skills and their sources:

```bash
# Installed OpenClaw skills
ls ~/.npm-global/lib/node_modules/openclaw/skills/

# Workspace skills (ours)
ls /home/kai-openclaw/.openclaw/workspace/skills/
```

- ✅ All skills are either OpenClaw built-in or workspace-built (ours)
- ⚠️ Third-party skill installed — review source and permissions

### 6e. Configuration Drift Check

Verify key security configurations haven't changed:

```bash
# UFW still active
ufw status 2>/dev/null | head -1

# SSH config — password auth should be disabled
grep -i "PasswordAuthentication" /etc/ssh/sshd_config 2>/dev/null

# OpenClaw gateway binding
python3 -c "
import json
with open('/home/kai-openclaw/.openclaw/openclaw.json') as f:
    config = json.load(f)
bind = config.get('gateway', {}).get('bind', 'unknown')
print(f'Gateway bind: {bind}')
" 2>/dev/null
```

- ✅ UFW active, password auth disabled, gateway bound to tailnet
- 🔴 Any security configuration changed from expected

### Monthly Report Format

```markdown
# Monthly Security Audit — YYYY-MM

**Period:** [month]
**Daily audits completed:** X/Y
**Alerts sent:** X (Y warnings, Z critical)

## Findings
[detailed findings from 6a-6e]

## Accepted Risks
- Gateway token auth not configured (task #2)
- [any other standing items]

## Recommendations
- [actionable items for Colin]

## Status
**Overall: ✅ HEALTHY** (or ⚠️/🔴)
```

Your final reply should be the monthly audit report (OpenClaw delivers it automatically to Colin's DM).

---

## Edge Cases

**No sudo access:**
- Most checks work without sudo
- For UFW and journalctl: note "limited visibility — no sudo" in log
- Recommend Colin review manually if critical checks can't run

**Service crashed mid-day:**
- This cron runs once daily — won't catch mid-day crashes
- Future enhancement: could add a more frequent lightweight heartbeat

**OpenClaw update available:**
- Note it but never auto-update
- Colin decides when to update (requires gateway restart)

**Disk filling fast:**
- If disk jumped >5% in 24h, flag as warning
- Check what's growing: `du -sh /home/kai-openclaw/.openclaw/workspace/*`

**npm audit finds vulnerabilities in dev dependencies:**
- Only flag production dependencies (`--production` flag)
- Dev-only vulnerabilities are lower risk — note but don't alert

**Credential found in a file:**
- Report file path and credential type
- NEVER include the actual credential value in any alert or log
- Recommend: rotate the key, remove from file, verify secrets dir is intact

**Gateway auth reminder fatigue:**
- Only mention gateway auth in weekly and monthly summaries
- Don't include in daily alerts (it's a known accepted risk)

---

## Schedule

- **When:** Daily 5:00am MST (12:00 UTC), Monday–Friday
- **Model:** Sonnet
- **Delivery:** Announce to Colin's DM. Reply NO_REPLY for all-clear days (suppresses delivery).
- **Timeout:** 300 seconds
- **Friday:** Extended run includes weekly summary + script audit
- **1st of month:** Extended run includes full monthly deep audit

---

## Dependencies

- `ss`, `df`, `free`, `uptime`, `last`, `systemctl`, `tailscale` — all available without sudo
- `journalctl` for SSH logs — may need sudo for full access
- `apt list --upgradable` — works without sudo
- `openclaw --version` and `npm view` — for version check
- `npm audit` — for dependency vulnerability scanning
- `grep`, `find` — for credential and script scanning
