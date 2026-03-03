CREATE TABLE meetings (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  fathom_id INTEGER UNIQUE,
  title TEXT NOT NULL,
  date TEXT NOT NULL,
  attendees TEXT,
  type TEXT DEFAULT 'unknown',
  tags TEXT,
  summary TEXT,
  decisions TEXT,
  action_items TEXT,
  commitments TEXT,
  big_three_alignment TEXT,
  transcript_url TEXT,
  share_url TEXT,
  leadership_notes TEXT,
  debrief_md TEXT,
  created_at TEXT DEFAULT (datetime('now'))
);
CREATE VIRTUAL TABLE meetings_fts USING fts5(
  title, summary, decisions, debrief_md,
  content=meetings, content_rowid=id
)
/* meetings_fts(title,summary,decisions,debrief_md) */;
CREATE TRIGGER meetings_ai AFTER INSERT ON meetings BEGIN
  INSERT INTO meetings_fts(rowid, title, summary, decisions, debrief_md)
  VALUES (new.id, new.title, new.summary, new.decisions, new.debrief_md);
END;
CREATE TRIGGER meetings_au AFTER UPDATE ON meetings BEGIN
  INSERT INTO meetings_fts(meetings_fts, rowid, title, summary, decisions, debrief_md)
  VALUES ('delete', old.id, old.title, old.summary, old.decisions, old.debrief_md);
  INSERT INTO meetings_fts(rowid, title, summary, decisions, debrief_md)
  VALUES (new.id, new.title, new.summary, new.decisions, new.debrief_md);
END;
