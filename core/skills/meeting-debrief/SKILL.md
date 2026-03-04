---
name: meeting-debrief
description: "Poll Fathom for new meeting transcripts, generate structured debriefs, save to Meetings DB and People DB, create tasks for [EXECUTIVE_FIRST_NAME]'s action items, and deliver to #meeting-debriefs."
---

# Meeting Debrief

Polls Fathom for unprocessed meetings, analyzes transcripts, extracts decisions/actions/people insights, saves to databases, and delivers debriefs to #meeting-debriefs.

Runs every 15 min during work hours (Mon–Fri, 7am–6pm [CLIENT_TZ_ABBREV]) via cron. Exits silently if nothing new.

---

## Setup

- **Fathom API:** `scripts/fathom-api.sh` (API key at `~/.openclaw/secrets/fathom-api-key`)
- **Meetings DB:** `db/meetings.db` — full debriefs, FTS5 searchable
- **People DB:** `db/people.db` — context snippets per person, FTS5 searchable
- **Debrief template:** `skills/meeting-debrief/references/debrief-template.md`
- **Delivery:** Group DM (`[GROUP_DM_CHANNEL_ID]`) via message tool

---

## Step 0: Check for new meetings

```bash
cd [WORKSPACE_ROOT]
bash scripts/fathom-api.sh new-since 20
```

Parse the JSON response. If `total_new == 0`:
- **Do NOT write anything to any file** — no memory log, no session log, no output
- **Do NOT append to `memory/YYYY-MM-DD.md`**
- **STOP immediately** — exit the skill, no further steps

If meetings found: process each one sequentially (most recent first).

---

## Step 1: Fetch transcript + summary

For each new meeting:

```bash
bash scripts/fathom-api.sh transcript {recording_id}
bash scripts/fathom-api.sh summary {recording_id}
```

Extract from the meetings list response:
- `recording_id` — unique Fathom ID
- `title` / `meeting_title` — meeting name
- `created_at` — date (extract YYYY-MM-DD)
- `calendar_invitees` — attendee names and emails
- `share_url` — link back to Fathom recording

The transcript is an array of `{speaker: {display_name}, text, timestamp}` entries.
The summary is `{summary: {markdown_formatted}}`.

---

## Step 2: Load attendee context

For each attendee, search the People DB:
```bash
sqlite3 db/people.db "SELECT p.name, p.role, p.company, GROUP_CONCAT(pn.content, ' | ') as notes
  FROM people p LEFT JOIN people_notes pn ON p.id = pn.person_id
  WHERE p.name LIKE '%{first_name}%' GROUP BY p.id LIMIT 1;"
```

Load `second-brain/team.md` for role context on Atlas team members.

---

## Step 3: Analyze transcript

Read the full transcript. Extract the following:

### 3a. Meeting metadata
- **Type**: classify as `1on1`, `team`, `l10`, `advisory`, `external`, or `standup`
  - Contains "1:1" or "1on1" in title → `1on1`
  - Contains "Standup" → `standup`
  - Contains "L10" → `l10`
  - Contains "Advisory" or "Coaching" and attendee is Zion → `advisory`
  - Contains "Waking Dragons" → `external` ([EXECUTIVE_FIRST_NAME]'s other business)
  - Has external invitees (non-atlasassistants.com domains) → `external`
  - Otherwise → `team`
- **Tags**: `{type}` + attendee first names lowercase (e.g., `1on1, lamya`)

### 3b. Summary (2–3 sentences)
What happened and key outcomes.

### 3c. Key discussion points (3–7 bullets)
Main topics discussed.

### 3d. Decisions made
Explicit decisions (not suggestions). Include who made them if clear.

### 3e. [EXECUTIVE_FIRST_NAME]'s action items — significant only
Things [EXECUTIVE_FIRST_NAME] explicitly committed to that are **strategic or material** — decisions to make, conversations to have, things that affect other people or projects.

**Extract:** decisions [EXECUTIVE_FIRST_NAME] owns, follow-ups with clients or stakeholders, strategic actions, anything that would visibly matter if missed.

**Skip:** small admin tasks ("send a file", "update the invite"), things already delegated, one-liners that take under 5 minutes.

Format: `[item] — due: [date or "TBD"]`

### 3f. Commitments from others — significant only
Things others committed to that **materially affect the business or [EXECUTIVE_FIRST_NAME]'s work**.

**Extract:** deliverables that [EXECUTIVE_FIRST_NAME] is depending on, things that affect clients, hiring, strategy, or money, commitments made in response to a direct ask.

**Skip:** routine items ("I'll send you that doc by EOD"), things [EA_FIRST_NAME] will just handle, status updates that are already in motion.

Format: `[Person]: [commitment] — due: [date or "TBD"]`

### 3g. People insights
For each attendee (except [EXECUTIVE_FIRST_NAME]), extract only what makes [AGENT_NAME] more effective as CoS:
- **Save**: working style, motivations, tension points, relationship dynamics, patterns, strategic context
- **Save**: major commitments made in this meeting
- **Skip**: one-off operational details, EA-level specifics

Note type for each insight:
- `dynamic` — how they operate, their energy, what motivates them
- `learned_fact` — something factual worth remembering
- `issue` — problem or concern they raised
- `commitment` — significant thing they committed to
- `decision` — decision they owned

### 3h. Leadership coaching ([EXECUTIVE_FIRST_NAME] only)
Write as an executive coach providing direct, specific feedback:
- How did [EXECUTIVE_FIRST_NAME] show up? What worked well?
- Could he have handled something better? Cite a specific moment from the transcript.
- Were there unspoken dynamics — tension, avoidance, someone disengaged, misalignment?
- One concrete growth area for [EXECUTIVE_FIRST_NAME] as a leader
- Tone: warm but honest, like a trusted coach. Not generic.
- Skip entirely for standups and very short syncs (<10 min)

---

## Step 4: Save to Meetings DB

```bash
sqlite3 db/meetings.db "INSERT OR REPLACE INTO meetings
  (fathom_id, title, date, attendees, type, tags, summary, decisions,
   action_items, commitments, share_url, leadership_notes, debrief_md)
  VALUES (
    {recording_id},
    '{title}',
    '{YYYY-MM-DD}',
    '{JSON array of attendee names}',
    '{type}',
    '{tags}',
    '{summary}',
    '{decisions text}',
    '{action items JSON}',
    '{commitments JSON}',
    '{share_url}',
    '{leadership_notes}',
    '{full debrief markdown}'
  );"
```

Use Python or careful escaping for text with quotes. Write to temp file and use `.read` for large content.

**IMPORTANT:** The `debrief_md` field must contain the FULL debrief markdown text, not a file path or reference. This content is rendered directly in Executive Dashboard's Meetings page.

---

## Step 5: Save to People DB

For each person insight extracted in Step 3g:

```bash
# Find or create person
PERSON_ID=$(sqlite3 db/people.db "SELECT id FROM people WHERE name LIKE '%{first_name}%' LIMIT 1;")

# If not found, insert
if [ -z "$PERSON_ID" ]; then
  sqlite3 db/people.db "INSERT INTO people (name, role, company, is_team_member) VALUES ('{name}', '{role}', '{company}', 0);"
  PERSON_ID=$(sqlite3 db/people.db "SELECT last_insert_rowid();")
fi

# Insert note
sqlite3 db/people.db "INSERT INTO people_notes
  (person_id, meeting_id, meeting_title, note_type, content, date)
  VALUES ({person_id}, {meeting_db_id}, '{title}', '{note_type}', '{content}', '{date}');"
```

---

## Step 6: Create tasks for [EXECUTIVE_FIRST_NAME]'s action items

For each action item identified in Step 3e:

```bash
sqlite3 [WORKSPACE_ROOT]/tasks.db "
  INSERT INTO tasks (title, status, priority, owner, source, notes, due_date, created_at, updated_at)
  VALUES (
    '{action item}',
    'backlog',
    'med',
    '[EXECUTIVE_FIRST_NAME]',
    'meeting:{meeting_title}',
    'From meeting: {meeting_title} on {date}',
    '{due_date or NULL}',
    datetime('now'), datetime('now')
  );"
```

---

## Step 7: Deliver to Group DM

Read `skills/meeting-debrief/references/debrief-template.md` for format.

Deliver each debrief to the group DM. If multiple meetings were processed, send one message per meeting.

**Post via message tool:**
```
message tool: action=send, channel=slack, target=[GROUP_DM_CHANNEL_ID]
Message: "📋 **{Title}** — {date formatted like 'Thu, Feb 27'} · {type} · {tags}\n\n{full debrief markdown}"
```

If the debrief is too long for one message (>3000 chars), split into multiple messages.

After posting via message tool, reply NO_REPLY (the message tool already delivered it).

---

## Step 7b: Context Management

After processing each meeting debrief (before moving to the next one):
1. The transcript and analysis are now saved to `db/meetings.db` and `db/people.db` — you no longer need them in context
2. If processing multiple meetings, do them one at a time: fetch transcript → analyze → save to DBs → post to group DM → then move to next meeting
3. Do NOT hold multiple transcripts in context simultaneously

After all meetings are processed, check your context usage with `session_status`. If above 50%, run a checkpoint:
- Append to `memory/YYYY-MM-DD.md`: meetings debriefed, key decisions, action items created
- Note: all debrief content is in `db/meetings.db` — no need to keep it in session memory

## Step 8: Log to memory (APPEND, never overwrite)

**CRITICAL:** Always APPEND to the daily log file. Never overwrite existing content.

First check if the memory file exists and has content:
```bash
LOG_FILE="[WORKSPACE_ROOT]/memory/$(date +%Y-%m-%d).md"
if [ -s "$LOG_FILE" ]; then
  echo "" >> "$LOG_FILE"  # Add blank line if file has content
fi
```

Then append the entry:
```
echo "## Meeting Debrief — {title} [{time}]" >> "$LOG_FILE"
echo "Debriefed: {title} | Attendees: {names} | Actions created: N | People notes: N" >> "$LOG_FILE"
```

**When no meetings found (total_new == 0):**
Do NOT log anything. No "Meeting Debrief Check" entry. No output. Just exit silently.

**Only log when meetings were actually processed.** Use `>>` (append) operator exclusively. Never use `>` (overwrite).

---

## Edge cases

- **Transcript empty or null**: Use Fathom's auto-summary only, note "transcript unavailable" in debrief
- **Very short meeting (<5 min)**: Skip leadership note, keep debrief brief
- **Already in DB** (duplicate fathom_id): Skip silently — `INSERT OR REPLACE` handles this
- **API error**: Log error to daily memory log, continue with next meeting
- **Multiple meetings**: Process all, deliver separate message per meeting to #meeting-debriefs
