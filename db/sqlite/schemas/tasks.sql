-- Tasks Database Schema
-- Manages tasks, projects, and activity tracking for the CoS agent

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
    status TEXT NOT NULL DEFAULT 'backlog' CHECK(status IN ('backlog', 'today', 'in_progress', 'needs_review', 'done', 'archive')),
    priority TEXT NOT NULL DEFAULT 'medium' CHECK(priority IN ('critical', 'high', 'medium', 'low')),
    project_id INTEGER REFERENCES projects(id),
    assigned_to TEXT DEFAULT 'agent',
    tags TEXT,  -- comma-separated (e.g., 'sacred-six,q1')
    notes TEXT,
    due_date TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now')),
    completed_at TEXT
);

CREATE TABLE IF NOT EXISTS activity_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    task_id INTEGER REFERENCES tasks(id),
    action TEXT NOT NULL,  -- 'created', 'status_change', 'note_added', 'priority_change'
    old_value TEXT,
    new_value TEXT,
    source TEXT,  -- 'morning-briefing', 'eod-report', 'manual', etc.
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

-- FTS5 for task search
CREATE VIRTUAL TABLE IF NOT EXISTS tasks_fts USING fts5(
    title, description, notes, tags,
    content='tasks',
    content_rowid='id'
);

-- Triggers to keep FTS in sync
CREATE TRIGGER IF NOT EXISTS tasks_ai AFTER INSERT ON tasks BEGIN
    INSERT INTO tasks_fts(rowid, title, description, notes, tags)
    VALUES (new.id, new.title, new.description, new.notes, new.tags);
END;

CREATE TRIGGER IF NOT EXISTS tasks_ad AFTER DELETE ON tasks BEGIN
    INSERT INTO tasks_fts(tasks_fts, rowid, title, description, notes, tags)
    VALUES ('delete', old.id, old.title, old.description, old.notes, old.tags);
END;

CREATE TRIGGER IF NOT EXISTS tasks_au AFTER UPDATE ON tasks BEGIN
    INSERT INTO tasks_fts(tasks_fts, rowid, title, description, notes, tags)
    VALUES ('delete', old.id, old.title, old.description, old.notes, old.tags);
    INSERT INTO tasks_fts(rowid, title, description, notes, tags)
    VALUES (new.id, new.title, new.description, new.notes, new.tags);
END;
