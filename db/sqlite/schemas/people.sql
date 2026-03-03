CREATE TABLE people (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  role TEXT,
  email TEXT,
  company TEXT,
  is_team_member INTEGER DEFAULT 0,
  background TEXT,
  created_at TEXT DEFAULT (datetime('now')),
  updated_at TEXT DEFAULT (datetime('now'))
);
CREATE TABLE people_notes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  person_id INTEGER NOT NULL REFERENCES people(id),
  meeting_id INTEGER,
  meeting_title TEXT,
  note_type TEXT NOT NULL CHECK(note_type IN ('dynamic','commitment','learned_fact','issue','decision','context')),
  content TEXT NOT NULL,
  date TEXT,
  created_at TEXT DEFAULT (datetime('now'))
);
CREATE VIRTUAL TABLE people_fts USING fts5(
  name, background,
  content=people, content_rowid=id
)
/* people_fts(name,background) */;
CREATE VIRTUAL TABLE notes_fts USING fts5(
  content, meeting_title,
  content=people_notes, content_rowid=id
)
/* notes_fts(content,meeting_title) */;
CREATE TRIGGER people_ai AFTER INSERT ON people BEGIN
  INSERT INTO people_fts(rowid, name, background) VALUES (new.id, new.name, new.background);
END;
CREATE TRIGGER notes_ai AFTER INSERT ON people_notes BEGIN
  INSERT INTO notes_fts(rowid, content, meeting_title) VALUES (new.id, new.content, new.meeting_title);
END;
