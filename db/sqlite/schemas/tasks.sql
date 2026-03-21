-- Tasks Database Schema
-- Manages tasks, projects, tags, alerts, and activity tracking for the EA agent

CREATE TABLE IF NOT EXISTS projects (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    description TEXT,
    status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active', 'completed', 'archived')),
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS tasks (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    title TEXT NOT NULL,
    description TEXT,
    status TEXT NOT NULL DEFAULT 'backlog' CHECK(status IN ('backlog', 'today', 'in_progress', 'blocked', 'needs_review', 'done', 'archive')),
    priority TEXT NOT NULL DEFAULT 'med' CHECK(priority IN ('high', 'med', 'low')),
    project_id INTEGER REFERENCES projects(id),
    owner TEXT NOT NULL DEFAULT 'Agent',
    due_date TEXT,
    blocked_by INTEGER REFERENCES tasks(id),
    blocked_reason TEXT,
    notes TEXT,
    checklist TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now')),
    completed_at TEXT
);

CREATE TABLE IF NOT EXISTS tags (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS task_tags (
    task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
    PRIMARY KEY (task_id, tag_id)
);

CREATE TABLE IF NOT EXISTS activity_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL CHECK(entity_type IN ('task', 'project')),
    entity_id INTEGER NOT NULL,
    action TEXT NOT NULL,
    details TEXT,
    actor TEXT NOT NULL DEFAULT 'Agent',
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_activity_entity ON activity_log(entity_type, entity_id);
CREATE INDEX IF NOT EXISTS idx_activity_created ON activity_log(created_at);

CREATE TABLE IF NOT EXISTS sacred_six_history (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    week_start TEXT NOT NULL,
    week_end TEXT NOT NULL,
    task_ids TEXT,
    task_titles TEXT,
    completed INTEGER DEFAULT 0,
    total INTEGER DEFAULT 6,
    created_at TEXT DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS alerts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    text TEXT NOT NULL,
    source TEXT NOT NULL,
    severity TEXT DEFAULT 'warning',
    status TEXT DEFAULT 'active',
    resolved_note TEXT,
    created_at TEXT DEFAULT (datetime('now')),
    resolved_at TEXT
);

CREATE TABLE IF NOT EXISTS task_comments (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    author TEXT NOT NULL DEFAULT 'Agent',
    content TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_task_comments_task ON task_comments(task_id);

-- FTS5 for task search
CREATE VIRTUAL TABLE IF NOT EXISTS tasks_fts USING fts5(
    title, description, notes,
    content='tasks',
    content_rowid='id'
);

-- Auto-update timestamp on task changes
CREATE TRIGGER IF NOT EXISTS tasks_updated_at AFTER UPDATE ON tasks
BEGIN UPDATE tasks SET updated_at=datetime('now') WHERE id=NEW.id; END;

-- Auto-log status changes to activity_log
CREATE TRIGGER IF NOT EXISTS tasks_activity_log AFTER UPDATE OF status ON tasks
BEGIN
  INSERT INTO activity_log (entity_type, entity_id, action, details, actor)
  VALUES ('task', NEW.id, 'status_changed', NEW.title || ': ' || OLD.status || ' -> ' || NEW.status, '[AGENT_NAME]');
END;

-- Triggers to keep FTS in sync
CREATE TRIGGER IF NOT EXISTS tasks_ai AFTER INSERT ON tasks BEGIN
    INSERT INTO tasks_fts(rowid, title, description, notes)
    VALUES (new.id, new.title, new.description, new.notes);
END;

CREATE TRIGGER IF NOT EXISTS tasks_ad AFTER DELETE ON tasks BEGIN
    INSERT INTO tasks_fts(tasks_fts, rowid, title, description, notes)
    VALUES ('delete', old.id, old.title, old.description, old.notes);
END;

CREATE TRIGGER IF NOT EXISTS tasks_au AFTER UPDATE ON tasks BEGIN
    INSERT INTO tasks_fts(tasks_fts, rowid, title, description, notes)
    VALUES ('delete', old.id, old.title, old.description, old.notes);
    INSERT INTO tasks_fts(rowid, title, description, notes)
    VALUES (new.id, new.title, new.description, new.notes);
END;

-- ──────────────────────────────────────
-- Onboarding Project & Tasks (pre-populated)
-- ──────────────────────────────────────

INSERT INTO projects (name, description, status)
VALUES ('Onboarding', 'Get started with your AI Executive Assistant — personalize, enrich knowledge, customize skills, and start operating.', 'active');

-- Phase 1: Orient (Day 1-2)
INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Review identity files (SOUL.md, USER.md, AGENTS.md)',
    'Read through your agent''s personality, your executive profile, and the operating rules. Adjust anything that doesn''t feel right.',
    'today', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 1.1 — Tell your agent: "Let''s review my identity files." Files: SOUL.md (personality/values), USER.md (your profile), AGENTS.md (operating rules).'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Dashboard tour — explore Big Three, Sacred Six, reports, and brain',
    'Log into your executive dashboard and explore each section to understand what''s available.',
    'today', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 1.2 — Sections: Big Three (priorities), Today''s Focus / Sacred Six (weekly tasks), Reports (SOD/EOD), Brain (knowledge vault), Meeting Debriefs.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Review cron schedule — understand when skills fire',
    'Review the automated skill schedule and adjust times if they don''t fit your routine.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 1.3 — Ask your agent: "Show me my cron schedule." Key skills: SOD (morning), EOD (afternoon), Inbox Triage (2x daily), Meeting Prep/Debrief, Weekly Review (Friday).'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Learn core commands — /checkpoint, /status, /memory, /tasks',
    'Familiarize yourself with the key commands and communication style.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 1.4 — Commands: /checkpoint (save context), /status (quick update), /memory (what agent remembers), /tasks (task board), /compact (compress context). Tip: give direct feedback like "Don''t do X, I prefer Y."'
);

-- Phase 2: Enrich (Day 3-5)
INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Complete company knowledge file — vision, targets, goals',
    'Fill in the gaps in brain/knowledge/company.md through an interview with your agent.',
    'backlog', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 2.1 — Tell your agent: "Let''s work on filling out my company knowledge file." Gaps to fill: vision statements (1/3/5-year), annual targets with metrics, annual goals with key outcomes, value descriptions.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Build out team directory — reports, board, org chart',
    'Populate brain/knowledge/team.md with your direct reports, advisors, and meeting rhythms.',
    'backlog', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 2.2 — Tell your agent: "Let''s build out my team file." Include: direct reports (name, role, 1:1 schedule), board/advisors, org chart context, key meeting rhythms.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Review EA integration profile (if applicable)',
    'Fill in details about your human EA''s working style, hours, and delegation boundaries in brain/knowledge/ea.md.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 2.3 — Skip if no human EA. Otherwise review ea.md for: working hours, communication preferences, additional responsibilities, delegation rules.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Set Big Three quarterly goals and first Sacred Six',
    'Define your 3 most important quarterly goals and your 6 priority tasks for this week.',
    'backlog', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 2.4 — Tell your agent: "Let''s set my Big Three goals." For each: goal title, what success looks like, key actions. Then set your first Sacred Six weekly tasks.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Share existing workflows and preferences',
    'Tell your agent about any recurring processes you already follow so they can be captured.',
    'backlog', 'low',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 2.5 — Think about: morning routine, meeting prep habits, follow-up processes, weekly/monthly rituals. Don''t force it — workflows.md grows naturally over time.'
);

-- Phase 3: Customize (Week 2)
INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Customize Start of Day and End of Day reports',
    'After receiving a few SOD/EOD reports, review what you like and tell your agent what to change.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 3.1-3.2 — Wait until you''ve received 2-3 reports before customizing. Consider: detail level, sections to add/remove, email summary format, tomorrow prep style.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Customize Weekly Review skill',
    'Review your Friday weekly review and adjust scoring, metrics, and next-week planning format.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 3.3 — After your first Weekly Review, tell your agent what you''d change: week scoring, metrics, planning detail level.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Customize Inbox Triage rules',
    'Set priority rules, sender importance, and categorization preferences for email triage.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 3.4 — Consider: VIP senders (always high priority), keyword triggers, category buckets, action thresholds (flag vs. mention).'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Review Meeting Prep and Debrief skills',
    'Customize what context matters in pre-meeting briefs and how action items are extracted.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 3.5 — After your first meeting cycle (prep → meeting → debrief), review and customize: context detail, action item extraction, special meeting types.'
);

-- Phase 4: Operate (Week 2-3)
INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Input first real projects and tasks',
    'Add your current work to the project and task system — 2-3 active projects with concrete tasks.',
    'backlog', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 4.1 — Tell your agent about your current projects. It will create project folders (plan.md + state.md) and populate the task board. Keep tasks concrete and completable.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Practice the feedback loop — give 3 corrections',
    'Give your agent at least 3 pieces of direct feedback to build the correction habit.',
    'backlog', 'high',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 4.2 — Examples: "Don''t summarize emails as bullets, use one-line summaries" or "Always flag emails from [name] as high priority." Your agent logs these to memory/corrections.md and learns.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Review permissions and security boundaries',
    'Understand what your agent can do autonomously vs. what needs your approval.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 4.3 — Ask your agent: "What''s my permission tier and what can you do autonomously?" Key: agent never commits you to meetings/contracts/financials without approval.'
);

INSERT INTO tasks (title, description, status, priority, project_id, owner, notes)
VALUES (
    'Walk through a meeting cycle (prep → meeting → debrief)',
    'Complete one full meeting integration cycle and review the output.',
    'backlog', 'med',
    (SELECT id FROM projects WHERE name = 'Onboarding'),
    'Executive',
    'Phase 4.4 — Requires Google Calendar + Fathom. Flow: prep fires afternoon before → you attend → Fathom records → debrief fires automatically. Review the debrief and give feedback.'
);

INSERT INTO activity_log (entity_type, entity_id, action, details, actor)
VALUES ('project', (SELECT id FROM projects WHERE name = 'Onboarding'), 'created', 'Onboarding project seeded during deployment', 'Atlas');
