---
name: meeting-prep
description: "Daily meeting prep briefs. Scans today's calendar, classifies each meeting, generates targeted prep briefs, creates 15-min prep blocks, and delivers to #meeting-prep. Triggers on 'meeting prep', 'prep my meetings', 'prep for today'."
---

# Meeting Prep

Scan today's calendar, classify each meeting, generate tailored prep briefs, block prep time, and deliver to Discord.

---

## Step 1 — Pull Tomorrow's Calendar

```bash
cd [WORKSPACE_ROOT]
./scripts/google-api.sh calendar-tomorrow
```

Extract each event:
- Event ID (for dedup)
- Title / Summary
- Start time, end time
- Attendees (emails + names)
- Description / notes
- Location or video link

**Skip:**
- All-day events (no prep needed)
- Events titled "Meeting Prep" or "Prep:" (these are our prep blocks)
- Events already past (if running mid-day)

---

## Step 2 — Check for Existing Briefs

Check if a brief has already been generated for each event today. Use a simple tracking approach:

```bash
# Check if brief already exists for this event
PREP_LOG="[WORKSPACE_ROOT]/meeting-prep/$(date +%Y-%m-%d).md"
```

If the event ID or event title + time already appears in today's prep log, skip it.

---

## Step 3 — Classify Each Meeting

Classify using this priority order:

### 3a. Calendar naming conventions (highest priority)
- `[Client]` prefix → **Client meeting**
- `[External]` prefix → **External meeting**
- `[1:1]` prefix → **Internal 1:1**
- `[Team]` prefix → **Team meeting**

### 3b. Attendee matching (if no naming convention)
Check attendee emails against known sources:

**Internal (Team/1:1):**
```sql
SELECT name, email FROM people WHERE type = 'internal';
```
Also check: `@atlasassistants.com` email domain.

If ALL attendees are internal:
- 2 people ([EXECUTIVE_FIRST_NAME] + 1) → **Internal 1:1**
- 3+ people → **Team meeting**

**Client:**
```bash
# For each non-internal attendee email, check Airtable
./scripts/airtable-api.sh client-by-email "<attendee_email>"
```
If any attendee matches a Project Atlas record → **Client meeting**

**External (default):**
If attendees don't match internal or client → **External meeting**

---

## Step 4 — Generate Prep Briefs

### 4a. Internal 1:1

```
📋 **1:1 Prep: [Person Name]**
⏰ [Time]

**Context:**
- Role: [from people.db]
- Last 1:1: [date + key topics from meetings.db]
- Recent notes: [from people_notes — commitments, issues, decisions]

**Open Items:**
- [Tasks involving this person or their area]
- [Commitments made in past meetings]
- [Issues flagged in meeting debriefs]

**Suggested Topics:**
- [Based on recent activity, open items, patterns]
```

**Data sources:**
```sql
-- Person context
SELECT * FROM people WHERE name LIKE '%[name]%';

-- Recent notes about this person
SELECT note_type, content, source, created_at
FROM people_notes
WHERE person_id = [id]
ORDER BY created_at DESC LIMIT 10;

-- Past meetings with this person
SELECT title, date, decisions, action_items, key_topics
FROM meetings
WHERE attendees LIKE '%[name]%'
ORDER BY date DESC LIMIT 5;
```

```bash
# Tasks related to this person
cd [WORKSPACE_ROOT]
sqlite3 tasks.db "SELECT id, title, status, notes FROM tasks WHERE owner LIKE '%[name]%' AND status NOT IN ('done', 'archive') ORDER BY priority;"
```

### 4b. Team Meeting

```
📋 **Team Meeting Prep: [Meeting Name]**
⏰ [Time] | Attendees: [list]

**Agenda/Context:**
- [From calendar description if available]
- [Standing agenda items for recurring meetings]

**Updates to Share:**
- [Recent task completions relevant to this team]
- [Decisions made since last meeting]
- [Blockers to raise]

**People Context:**
- [Key notes for each attendee from people.db]
```

**Data sources:** Same as 1:1 but for all attendees, plus:
```sql
-- Tasks completed since last occurrence of this meeting
SELECT title, completed_at FROM tasks
WHERE status = 'done'
  AND date(completed_at) >= date('now', '-7 days')
ORDER BY completed_at DESC;
```

### 4c. Client Meeting

```
📋 **Client Prep: [Client Name] — [Company]**
⏰ [Time]

**Relationship Summary:**
- Stage: [from Project Atlas]
- RAG: [rating]
- EA: [name] | Type: [PT/FT]
- Package: [fee] | Since: [date joined]
- Client Pulse: [status]
- Buy-In: [level] | Progress: [status]

**Recent Updates:**
[Last 3-5 comments from Project Atlas record]

**Past Meetings:**
[Last 2-3 meetings from meetings.db with key topics/decisions]

**Open Items:**
- [Commitments from people.db]
- [Tasks related to this client]

**Talking Points:**
- [Based on RAG status, recent updates, any issues to address]
```

**Data sources:**
```bash
# Search by attendee email first, fall back to name
./scripts/airtable-api.sh client-by-email "<email>"
# Then get comments
./scripts/airtable-api.sh comments tblU5TUJSvtxoIoOK <record_id> 5
```

```sql
-- Past meetings with this client
SELECT title, date, decisions, action_items
FROM meetings
WHERE attendees LIKE '%[client_name]%'
ORDER BY date DESC LIMIT 3;

-- People notes
SELECT note_type, content FROM people_notes
WHERE person_id = (SELECT id FROM people WHERE name LIKE '%[client_name]%')
ORDER BY created_at DESC LIMIT 5;
```

### 4d. External Meeting (Prospect/Partner/Discovery)

```
📋 **External Prep: [Person Name] — [Company]**
⏰ [Time]

**Who They Are:**
- Name: [full name]
- Role: [title at company]
- Company: [name + brief description]
- Background: [LinkedIn summary / professional background]
- Relevant context: [mutual connections, industry overlap, how they found us]

**Their Company:**
- What they do: [brief]
- Size/stage: [if findable]
- Industry: [relevant to Atlas?]

**Meeting Purpose:**
- [From calendar description or best guess]

**Suggested Approach:**
- [Key questions to ask]
- [Relevant Atlas offerings to discuss]
- [Any preparation needed]
```

**Data sources:**
```bash
# Web research on the person
# Use web_search for: "[person name] [company]"
# Use web_fetch on their LinkedIn or company website if available
```

Check calendar description for context about the meeting purpose. Check if they submitted a client intake form:
```bash
# Check if they're in the intake form table
curl -s "https://api.airtable.com/v0/appohxXFJpvOporse/tblndtfFSJAvX5Ym1" \
  -H "Authorization: Bearer $(cat ~/.openclaw/secrets/airtable-api-key)" \
  -G --data-urlencode "filterByFormula=FIND('[email]', Email)" \
  --data-urlencode "maxRecords=1"
```

---

## Step 5 — Create Prep Time Blocks

For each meeting (or batch of back-to-backs), create a 15-minute calendar event:

**Logic:**
1. Sort meetings by start time
2. Group back-to-back meetings (gap < 15 min between end of one and start of next)
3. For each group:
   - Single meeting: create 15-min block ending at meeting start
   - Back-to-back batch: create 15-min block ending at first meeting's start
4. Skip if a "Prep:" or "Meeting Prep" event already exists in that time slot

**Create the event:**
```bash
./scripts/google-api.sh calendar-create '{
  "summary": "Prep: [Meeting names]",
  "description": "Meeting prep briefs posted in #meeting-prep on Slack",
  "start": {"dateTime": "[start_iso]", "timeZone": "[CLIENT_TIMEZONE]"},
  "end": {"dateTime": "[end_iso]", "timeZone": "[CLIENT_TIMEZONE]"},
  "reminders": {"useDefault": false, "overrides": [{"method": "popup", "minutes": 5}]}
}'
```

**Edge cases:**
- First meeting of the day starts before 7am → skip prep block
- Meeting starts at day start (e.g., 8am, nothing before) → create 7:45-8:00 block
- Prep block would overlap another meeting → skip it, note in the brief

---

## Step 6 — Deliver to Group DM

Post all briefs to the group DM ([EXECUTIVE_FIRST_NAME] + [EA_FIRST_NAME] + [AGENT_NAME]).

**Post via message tool:**
```
message tool: action=send, channel=slack, target=[GROUP_DM_CHANNEL_ID]
Message: "📋 **Meeting Prep** — {date formatted like 'Friday, Feb 28'} | {count} meetings\n\n{all briefs combined}"
```

If the combined briefs are too long for one message (>3000 chars), split into multiple messages.

After posting via message tool, reply NO_REPLY (the message tool already delivered it).

End with: *"Review the prep briefs — flag anything that needs more research or adjustments."*

---

## Step 7 — Log & Save

Append all briefs to the prep log (use `>>`, never `>`):
```
[WORKSPACE_ROOT]/meeting-prep/YYYY-MM-DD.md
```

Format:
```markdown
# Meeting Prep — YYYY-MM-DD

## [Time] [Meeting Title] (type: [internal-1on1|team|client|external])
[Full brief content]

---
```

Append to session log:
```
## Meeting Prep [HH:MM UTC]
**Meetings prepped:** [count]
- [Time] [Title] ([type])
- [Time] [Title] ([type])
**Prep blocks created:** [count]
**Skipped (already prepped):** [count]
```

---

## Edge Cases

**No meetings today:**
- Post: "No meetings on the calendar today — focus day! 🎯"
- Don't create any prep blocks

**Weekend:**
- Skip entirely unless meetings exist on the calendar

**Cancelled meetings:**
- If calendar event has status "cancelled", skip it

**Recurring meetings with no new context:**
- Still generate a brief but note "No new updates since last [meeting name]"

**Airtable API unavailable:**
- Fall back to people.db + meetings.db only for client meetings
- Note in the brief: "CRM data unavailable — using local context only"

**Web research fails for external meetings:**
- Note: "Limited public info available"
- Still include calendar description and any attendee emails for context

**Token refresh needed:**
- google-api.sh auto-refreshes tokens
- Airtable tokens don't expire (personal access token)

---

## Schedule

- **When:** Daily 3:00pm [CLIENT_TZ_ABBREV] (22:00 UTC), Monday–Friday — preps TOMORROW's meetings
- **Model:** Sonnet
- **Delivery:** Group DM (`[GROUP_DM_CHANNEL_ID]`) via message tool
- **Timeout:** 300 seconds (web research for externals can be slow)
- **Cron pattern:** Cron → main session → sessions_send to group DM session

---

## Trigger

Triggered by inter-session message from main session (relayed from Meeting Prep cron). Can also be triggered manually by saying "meeting prep", "prep my meetings", etc.

---

## Naming Conventions (align with [EA_FIRST_NAME])

Ask [EXECUTIVE_FIRST_NAME] to align with [EA_FIRST_NAME] on these calendar naming conventions:
- `[Client] Company Name — Topic`
- `[External] Name — Topic`
- `[1:1] Name`
- `[Team] Meeting Name`

Until conventions are adopted, the skill falls back to attendee matching which works but is slower.
