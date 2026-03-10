import { NextRequest, NextResponse } from "next/server";
import { getMeetingsDb, getPeopleDb } from "@/lib/meetings-db";

export function GET(
  _req: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  return params.then(({ id }) => {
    const db = getMeetingsDb();
    const meeting = db.prepare("SELECT * FROM meetings WHERE id = ?").get(id);

    if (!meeting) {
      return NextResponse.json({ error: "Not found" }, { status: 404 });
    }

    // Get people notes related to this meeting
    const meetingData = meeting as Record<string, unknown>;
    let peopleNotes: unknown[] = [];
    try {
      const pdb = getPeopleDb();
      peopleNotes = pdb
        .prepare(
          `SELECT pn.*, p.name as person_name, p.role as person_role
           FROM people_notes pn
           JOIN people p ON p.id = pn.person_id
           WHERE pn.meeting_title = ?
           ORDER BY pn.created_at`
        )
        .all(meetingData.title as string);
    } catch {
      // People DB might not have notes for this meeting
    }

    return NextResponse.json({ meeting, peopleNotes });
  });
}
