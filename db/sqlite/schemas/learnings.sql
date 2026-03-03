-- Learnings Database Schema
-- Agent-specific memory overflow, patterns, and insights

CREATE TABLE IF NOT EXISTS learnings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category TEXT NOT NULL CHECK(category IN ('preference', 'decision', 'pattern', 'technical', 'relationship', 'context')),
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  source TEXT,
  created_at TEXT DEFAULT (datetime('now')),
  updated_at TEXT DEFAULT (datetime('now'))
);

CREATE VIRTUAL TABLE IF NOT EXISTS learnings_fts USING fts5(
  title, content, category,
  content=learnings,
  content_rowid=id
);

CREATE TRIGGER IF NOT EXISTS learnings_ai AFTER INSERT ON learnings BEGIN
  INSERT INTO learnings_fts(rowid, title, content, category) VALUES (new.id, new.title, new.content, new.category);
END;

CREATE TRIGGER IF NOT EXISTS learnings_ad AFTER DELETE ON learnings BEGIN
  INSERT INTO learnings_fts(learnings_fts, rowid, title, content, category) VALUES ('delete', old.id, old.title, old.content, old.category);
END;

CREATE TRIGGER IF NOT EXISTS learnings_au AFTER UPDATE ON learnings BEGIN
  INSERT INTO learnings_fts(learnings_fts, rowid, title, content, category) VALUES ('delete', old.id, old.title, old.content, old.category);
  INSERT INTO learnings_fts(rowid, title, content, category) VALUES (new.id, new.title, new.content, new.category);
END;
