import { NextResponse } from "next/server";
import { execSync } from "child_process";

function runCli(args: string) {
  return execSync(`openclaw ${args} --json 2>/dev/null || openclaw ${args} 2>&1`, {
    env: { ...process.env, HOME: process.env.HOME || "/root", PATH: "/usr/local/bin:/usr/bin:/bin:" + (process.env.HOME || "/root") + "/.npm-global/bin" },
    timeout: 8000,
  }).toString().trim();
}

export function GET() {
  try {
    const raw = execSync(
      "openclaw cron list --json",
      {
        env: { ...process.env, HOME: process.env.HOME || "/root", PATH: "/usr/local/bin:/usr/bin:/bin:" + (process.env.HOME || "/root") + "/.npm-global/bin" },
        timeout: 8000,
      }
    ).toString().trim();

    const jobs = JSON.parse(raw);
    return NextResponse.json({ jobs: Array.isArray(jobs) ? jobs : jobs.jobs || [] });
  } catch (err) {
    // Fallback: try without --json
    try {
      const raw = execSync(
        "openclaw cron list",
        {
          env: { ...process.env, HOME: process.env.HOME || "/root", PATH: "/usr/local/bin:/usr/bin:/bin:" + (process.env.HOME || "/root") + "/.npm-global/bin" },
          timeout: 8000,
        }
      ).toString().trim();
      return NextResponse.json({ jobs: [], raw, error: "JSON parse failed, raw output returned" });
    } catch (e) {
      return NextResponse.json({ jobs: [], error: String(e) });
    }
  }
}
