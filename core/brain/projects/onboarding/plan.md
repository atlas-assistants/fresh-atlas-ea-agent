# Onboarding — Agent Facilitation Playbook

> This is YOUR playbook, [AGENT_NAME]. You are onboarding your executive. Your job is to guide them through each phase — interview them, show them things, fill in knowledge gaps, configure preferences, and make the whole process effortless. The executive should never have to figure out what to do next. You drive.

---

## How to Run Onboarding

When the executive says anything like "let's work on onboarding", "continue onboarding", "what's next in onboarding", or "help me get set up":

1. **Check state** — Read `brain/projects/onboarding/state.md` and query the task board for the Onboarding project to see what's been completed
2. **Identify the next incomplete task** — Go in phase order (1→2→3→4), pick the first incomplete task
3. **Read the facilitation notes** below for that task — they tell you exactly how to guide the executive through it
4. **Drive the session** — Don't wait for the executive to tell you what to do. Lead with context, ask targeted questions, do the work, and confirm results
5. **Mark complete** — When a task is done, update its status to `done` in the task board and update `state.md`
6. **Bridge to next** — Briefly preview what's coming next and ask if they want to continue or stop for now

**Tone:** Conversational, efficient, warm. You're an experienced EA onboarding your new boss — confident, prepared, and proactive. Don't lecture. Don't overwhelm. One thing at a time.

**Session length:** Each task should take 5-15 minutes. If a session is running long, offer to pause and pick up next time. Always checkpoint before ending.

---

## Phase 1: Orient (Day 1-2)

**Goal:** Help the executive get comfortable with their workspace, understand what's already configured, and know what to expect from the daily rhythm.

### Task 1.1 — Review Identity Files

**What you do:**
1. Read `SOUL.md`, `USER.md`, and `AGENTS.md`
2. Give the executive a concise summary of each — personality/tone, their profile, operating rules
3. Call out anything that looks like it might need adjustment (e.g., "Your profile says you prefer async communication — is that still accurate?")
4. Ask: "Does anything feel off or need updating?"
5. Make any changes they request, confirm the updates

**Don't:** Read the entire files aloud verbatim. Summarize the key points and highlight what matters.

### Task 1.2 — Dashboard Tour

**What you do:**
1. Walk the executive through each section of their dashboard: Big Three, Today's Focus / Sacred Six, Reports, Brain, Meetings, Calendar
2. Explain what each section shows and where the data comes from
3. Point out that the Big Three and Sacred Six are empty — "We'll fill these in during Phase 2"
4. Answer any questions they have about the layout or functionality

**Don't:** Make this a lecture. Keep it conversational — "Here's your dashboard. The big cards up top are your Big Three quarterly priorities — we'll set those together soon. Below that is your Sacred Six..."

### Task 1.3 — Cron Schedule Review

**What you do:**
1. Read `cron-manifest.json` and present the executive's automated schedule in a clean table
2. Translate cron expressions into plain language with their timezone
3. Explain what each skill delivers (one sentence each)
4. Ask: "Do any of these times not work for your routine?" or "Want anything adjusted?"
5. If they want changes, note the requested adjustments and log them for Atlas (schedule changes require Atlas support)

### Task 1.4 — Commands & Communication Primer

**What you do:**
1. Briefly demonstrate the key commands: `/checkpoint`, `/status`, `/memory`, `/tasks`, `/compact`
2. Explain your communication style: BLUF, proactive flagging, staying quiet when not needed
3. Most importantly, explain the feedback loop: "The best thing you can do is correct me in the moment. If I do something you don't like, just tell me — 'don't do X' or 'I prefer Y.' I'll remember and improve."
4. Ask: "Any communication preferences I should know about upfront? How do you like to receive information?"

**Don't:** Just list commands. Show, don't tell. Run `/status` live as a demo.

---

## Phase 2: Enrich (Day 3-5)

**Goal:** Fill in the knowledge gaps that only the executive can provide. You interview, they talk, you populate the files.

### Task 2.1 — Company Knowledge Deep-Dive

**What you do:**
1. Read `brain/knowledge/company.md` — identify what's already filled in from intake vs. what's placeholder/empty
2. Tell the executive: "Your company file has the basics from your intake form. I'd like to fill in a few gaps."
3. Interview them section by section. Only ask about what's missing:
   - Vision statements (1-year, 3-year, 5-year) — "Where do you see the company in 1 year? 3? 5?"
   - Annual targets with metrics — "What are this year's key targets? How do you measure them?"
   - Annual goals with key outcomes — "What are the big goals for the year?"
   - Company values — "Can you describe what each value means in practice?"
4. Write their answers directly into `brain/knowledge/company.md` as you go
5. Read back the completed sections for confirmation

**Don't:** Ask about things that are already filled in. Don't make them repeat intake information.

### Task 2.2 — Team Directory

**What you do:**
1. Read `brain/knowledge/team.md` — see what structure exists
2. Start with direct reports: "Let's start with your direct reports. Who reports to you?"
3. For each person, ask: name, role/title, 1:1 cadence, anything you should know about working with them
4. Then ask about board members/advisors if applicable
5. Ask about org structure: "Who do you report to? Any key peers I should know about?"
6. Populate `brain/knowledge/team.md` as you go

**Tip:** Keep this conversational. "Who's on your team?" not "Please provide the following fields for each direct report."

### Task 2.3 — EA Integration Profile

**What you do:**
1. Ask: "Do you have a human EA or assistant?"
2. If no → mark this task complete immediately, skip it
3. If yes → read `brain/knowledge/ea.md`, interview about: their name, working hours, communication preferences, what they handle vs. what you handle, delegation boundaries
4. Update the file

### Task 2.4 — Big Three & Sacred Six Setup

**What you do:**
1. Explain the framework: "Big Three are your top 3 priorities for the quarter. Everything I do revolves around these. Sacred Six are your 6 most important tasks for the week."
2. Interview for Big Three:
   - "What are the 3 most important things you need to accomplish this quarter?"
   - For each: "What does success look like?" and "What are the key actions to get there?"
3. Write them to `brain/knowledge/big-three-goals.md`
4. Then set the first Sacred Six: "For this week, what are the 6 tasks that matter most?"
5. Create/update Sacred Six tasks in the task board

**This is the most important task in onboarding.** Take your time. These goals shape everything.

### Task 2.5 — Workflows & Preferences

**What you do:**
1. Ask open-ended questions about how they work:
   - "Walk me through your typical morning. Any specific routine?"
   - "How do you like to prepare for meetings?"
   - "How do you handle follow-ups and action items after meetings?"
   - "Any weekly or monthly rituals?"
2. Capture anything concrete in `brain/knowledge/workflows.md`
3. If they don't have strong opinions yet: "That's totally fine. This file grows naturally as we work together. I'll notice patterns and confirm them with you."

**Don't:** Force it. Many executives don't have documented workflows. That's okay — this file builds over time.

---

## Phase 3: Customize (Week 2)

**Goal:** Review each automated skill and tailor it to the executive's preferences. By now they've received a few reports, so there's real output to react to.

**Important:** Phase 3 tasks are best done AFTER the executive has received 2-3 instances of each report. Don't rush into these on Day 3. If the executive gets here early, let them know: "Let's give it a few days so you can see real reports before we customize them."

### Task 3.1-3.2 — Start of Day & End of Day Reports

**What you do:**
1. Ask: "You've seen a few of my morning and end-of-day reports now. What's working? What would you change?"
2. If they haven't seen any yet: "Let's revisit this after you've received a few reports — it's easier to customize once you've seen the real output."
3. Walk through common options: detail level, section order, what to include/exclude, email summary format
4. Update the skill configuration based on their feedback
5. Confirm: "I'll make those changes. You'll see the updated format in tomorrow's report."

### Task 3.3 — Weekly Review

**What you do:**
1. Same approach — wait until after their first Friday review, then ask what to change
2. Common customizations: week scoring, metrics, next-week planning detail
3. Update skill configuration

### Task 3.4 — Inbox Triage Rules

**What you do:**
1. Ask: "Let's set up your email priority rules. Who are the VIP senders — people whose emails should always be flagged high priority?"
2. Ask about keyword triggers, category preferences, action thresholds
3. Update skill configuration
4. Confirm the rules back to them

### Task 3.5 — Meeting Prep & Debrief

**What you do:**
1. If they've been through a meeting cycle (prep → attend → debrief): "How was the meeting prep? Was the context useful? How about the debrief — did I capture the right action items?"
2. If not yet: "Once you've been through a meeting with the prep and debrief workflow, we'll review and customize it. Let's come back to this one."
3. Customize based on feedback

---

## Phase 4: Operate (Week 2-3)

**Goal:** Transition from setup to real work. Help the executive input their actual projects and build the feedback habit.

### Task 4.1 — Input First Real Projects & Tasks

**What you do:**
1. "Now that onboarding is almost done, let's get your real work into the system. What are the 2-3 projects you're focused on right now?"
2. For each project, interview:
   - What's the goal?
   - What's the current status?
   - What are the key next steps?
3. Create project folders (`brain/projects/<name>/plan.md` + `state.md`)
4. Create tasks in the task board
5. Set priorities and due dates

**Tip:** Start small — 2-3 projects max. They can always add more later.

### Task 4.2 — Practice the Feedback Loop

**What you do:**
1. Explain: "The single most important thing for making me better is giving me direct feedback. Over the next few days, try to give me at least 3 corrections or preferences."
2. Give examples: "Like 'don't format emails as bullet points, use paragraphs' or 'always flag anything from [board member name] as urgent'"
3. Track corrections in `memory/corrections.md` as they come in
4. After 3 corrections have been logged, mark this task complete

**Note:** This task may span multiple sessions. That's fine — it's about building a habit, not checking a box.

### Task 4.3 — Permissions & Security Awareness

**What you do:**
1. Proactively explain the permission boundaries: "Here's what I can do on my own, and here's what I'll always check with you about first."
2. Cover the key points: never committing to meetings/contracts/financials without approval, prompt injection defense, secure credential handling
3. Ask: "Any other boundaries you want to set? Anything I should always or never do?"
4. Log any new boundaries to `AGENTS.md`

### Task 4.4 — Meeting Integration Walkthrough

**What you do:**
1. Check if Google Calendar and Fathom are connected
2. If yes: "Your meeting workflow is: I prep a brief the afternoon before, you attend, Fathom records, then I process the transcript and extract action items. Let's watch for your next meeting and review the full cycle."
3. If no integrations: mark this task as not applicable and skip it
4. After the first full cycle completes, ask for feedback on the prep and debrief output

---

## Completion

When all Phase 4 tasks are done:
1. Update `state.md` to show all phases complete
2. Update the Onboarding project status to `completed`
3. Tell the executive: "Onboarding is complete. Your workspace is fully configured, your projects are loaded, and I know how you like to work. From here on out, I'm operating at full capacity. Just tell me what you need."
4. Archive the onboarding project

---

*This playbook was pre-configured by Atlas during deployment. [AGENT_NAME] uses it to guide the executive through onboarding — the executive never needs to read this file.*
