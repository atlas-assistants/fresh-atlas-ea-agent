import Database from "better-sqlite3";
import path from "path";

const WORKSPACE = process.env.WORKSPACE_PATH || process.env.WORKSPACE_PATH || process.env.HOME + "/.openclaw/workspace";
const MEETINGS_DB = path.join(WORKSPACE, "db/meetings.db");
const PEOPLE_DB = path.join(WORKSPACE, "db/people.db");

let meetingsDb: Database.Database | null = null;
let peopleDb: Database.Database | null = null;

export function getMeetingsDb(): Database.Database {
  if (!meetingsDb) {
    meetingsDb = new Database(MEETINGS_DB);
    meetingsDb.pragma("journal_mode = WAL");
  }
  return meetingsDb;
}

export function getPeopleDb(): Database.Database {
  if (!peopleDb) {
    peopleDb = new Database(PEOPLE_DB);
    peopleDb.pragma("journal_mode = WAL");
  }
  return peopleDb;
}

export interface Meeting {
  id: number;
  fathom_id: number | null;
  title: string;
  date: string;
  attendees: string | null;
  type: string;
  tags: string | null;
  summary: string | null;
  decisions: string | null;
  action_items: string | null;
  commitments: string | null;
  big_three_alignment: string | null;
  transcript_url: string | null;
  share_url: string | null;
  leadership_notes: string | null;
  debrief_md: string | null;
  created_at: string;
}

export interface Person {
  id: number;
  name: string;
  role: string | null;
  email: string | null;
  company: string | null;
  is_team_member: number;
  background: string | null;
}

export interface PersonNote {
  id: number;
  person_id: number;
  meeting_id: number | null;
  meeting_title: string | null;
  note_type: string;
  content: string;
  date: string | null;
  created_at: string;
}
