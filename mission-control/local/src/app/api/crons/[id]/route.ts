import { NextRequest, NextResponse } from "next/server";
import { execSync } from "child_process";

const ENV = {
  ...process.env,
  HOME: process.env.HOME || "/root",
  PATH: "/usr/local/bin:/usr/bin:/bin:" + (process.env.HOME || "/root") + "/.npm-global/bin",
};

export async function PATCH(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const body = await req.json();

  try {
    if ("enabled" in body) {
      execSync(
        `openclaw cron edit ${id} --${body.enabled ? "enable" : "disable"}`,
        { env: ENV, timeout: 8000 }
      );
    }
    return NextResponse.json({ ok: true });
  } catch (err) {
    return NextResponse.json({ error: String(err) }, { status: 500 });
  }
}
