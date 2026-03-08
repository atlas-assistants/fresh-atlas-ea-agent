import { NextResponse } from "next/server";
import { getDb, getWorkspacePath } from "@/lib/db";
import fs from "fs";
import path from "path";
import { execSync } from "child_process";

function safeExec(cmd: string): string {
  try {
    return execSync(cmd, { timeout: 5000, encoding: "utf-8" }).trim();
  } catch {
    return "";
  }
}

export const dynamic = "force-dynamic";

export function GET() {
  const workspace = getWorkspacePath();
  const db = getDb();

  // ── Infrastructure Health ──
  // Disk
  const dfOut = safeExec("df -h / | tail -1");
  const dfParts = dfOut.split(/\s+/);
  const disk = {
    total: dfParts[1] || "?",
    used: dfParts[2] || "?",
    available: dfParts[3] || "?",
    percent: parseInt(dfParts[4] || "0"),
  };

  // Memory
  const freeOut = safeExec("free -h | head -2 | tail -1");
  const freeParts = freeOut.split(/\s+/);
  const memory = {
    total: freeParts[1] || "?",
    used: freeParts[2] || "?",
    available: freeParts[6] || freeParts[3] || "?",
  };
  const memAvailGB = parseFloat(memory.available.replace(/[^0-9.]/g, ""));
  const memUnit = memory.available.replace(/[0-9.]/g, "");

  // Load & uptime
  const uptimeOut = safeExec("uptime");
  const loadMatch = uptimeOut.match(/load average:\s*([\d.]+)/);
  const uptimeMatch = uptimeOut.match(/up\s+(.+?),\s+\d+\s+user/);
  const load = loadMatch ? parseFloat(loadMatch[1]) : 0;
  const uptimeStr = uptimeMatch ? uptimeMatch[1].trim() : "unknown";

  // ── Services ──
  const services = [
    { name: "OpenClaw Gateway", cmd: "systemctl is-active openclaw-gateway 2>/dev/null || echo 'checking'" },
    { name: "Executive Dashboard", cmd: "systemctl is-active mission-control" },
    { name: "Tailscale", cmd: "systemctl is-active tailscaled" },
    { name: "SSH", cmd: "systemctl is-active ssh" },
    { name: "Auto Updates", cmd: "systemctl is-active unattended-upgrades" },
  ].map((s) => {
    const result = safeExec(s.cmd);
    // OpenClaw gateway may not be a systemd service — check process
    let status = result;
    if (s.name === "OpenClaw Gateway" && result !== "active") {
      const gwCheck = safeExec("pgrep -f openclaw-gatewa >/dev/null 2>&1 && echo active || echo inactive");
      status = gwCheck;
    }
    return { name: s.name, status: status === "active" ? "active" : "inactive" };
  });

  // ── Tailscale ──
  const tsStatus = safeExec("tailscale status 2>/dev/null | head -5");
  const tsConnected = tsStatus.includes("100.");

  // ── Open Ports ──
  const portsRaw = safeExec("ss -tlnp 2>/dev/null | grep LISTEN");
  const ports = portsRaw.split("\n").filter(Boolean).map((line) => {
    const parts = line.split(/\s+/);
    const addr = parts[3] || "";
    const processInfo = parts.slice(5).join(" ");
    const nameMatch = processInfo.match(/\("([^"]+)"/);
    return {
      address: addr,
      process: nameMatch ? nameMatch[1] : "unknown",
    };
  });

  // Known expected ports
  const expectedAddresses = [
    "127.0.0.1:18789", "127.0.0.1:18791", "127.0.0.1:18792",
    "127.0.0.1:18800", "0.0.0.0:18801",
    "127.0.0.54:53", "127.0.0.53%lo:53",
    "127.0.0.1:631", "[::1]:631", "[::1]:18789", "[::1]:3350",
    "*:3389",
  ];
  const unexpectedPorts = ports.filter((p) => {
    const addr = p.address;
    // Allow Tailscale ephemeral ports
    if (addr.startsWith("127.0.0.1:") || addr.startsWith("[::1")) return false;
    return !expectedAddresses.some((e) => addr === e || addr.includes(e));
  });

  // ── Pending Updates ──
  const updatesRaw = safeExec("apt list --upgradable 2>/dev/null | grep -v Listing");
  const pendingUpdates = updatesRaw ? updatesRaw.split("\n").filter(Boolean).length : 0;
  const securityUpdates = updatesRaw ? updatesRaw.split("\n").filter((l) => l.includes("-security")).length : 0;

  // ── OpenClaw Version ──
  const currentVersion = safeExec("openclaw --version 2>/dev/null");
  const latestVersion = safeExec("npm view openclaw version 2>/dev/null");
  const versionUpToDate = currentVersion === latestVersion;

  // ── Secrets Permissions ──
  const secretsDir = path.join(process.env.HOME || "", ".openclaw", "secrets");
  let secretsOk = true;
  let secretFiles: { name: string; perms: string; ok: boolean }[] = [];
  if (fs.existsSync(secretsDir)) {
    const files = fs.readdirSync(secretsDir);
    secretFiles = files.map((f) => {
      const stat = fs.statSync(path.join(secretsDir, f));
      const mode = (stat.mode & 0o777).toString(8);
      const ok = mode === "600";
      if (!ok) secretsOk = false;
      return { name: f, perms: mode, ok };
    });
  }

  // ── MEMORY.md ──
  const memoryMdPath = path.join(workspace, "MEMORY.md");
  const memoryMdSize = fs.existsSync(memoryMdPath) ? fs.statSync(memoryMdPath).size : 0;
  const memoryMdLimit = 4608; // 4.5KB
  const memoryMdPercent = Math.round((memoryMdSize / memoryMdLimit) * 100);

  // ── Security Logs ──
  const secLogsDir = path.join(workspace, "security-logs");
  let securityLogs: { date: string; status: string; content: string }[] = [];
  if (fs.existsSync(secLogsDir)) {
    const logFiles = fs.readdirSync(secLogsDir)
      .filter((f) => f.endsWith(".md"))
      .sort()
      .reverse()
      .slice(0, 14); // Last 14 days

    securityLogs = logFiles.map((f) => {
      const content = fs.readFileSync(path.join(secLogsDir, f), "utf-8");
      const date = f.replace(".md", "");
      // Extract overall status
      let status = "unknown";
      if (content.includes("ALL CLEAR") || content.includes("✅")) status = "clear";
      else if (content.includes("🔴") || content.includes("CRITICAL")) status = "critical";
      else if (content.includes("⚠️") || content.includes("WARNING")) status = "warning";
      return { date, status, content };
    });
  }

  // ── Task Health (keep for alerts section) ──
  const overdue = (db.prepare(
    `SELECT COUNT(*) as count FROM tasks WHERE due_date < date('now') AND status NOT IN ('done', 'cancelled', 'archive')`
  ).get() as { count: number }).count;

  const blocked = (db.prepare(
    `SELECT COUNT(*) as count FROM tasks WHERE status = 'blocked'`
  ).get() as { count: number }).count;

  const p1Open = (db.prepare(
    `SELECT COUNT(*) as count FROM tasks WHERE priority = 'high' AND status NOT IN ('done', 'archive', 'cancelled')`
  ).get() as { count: number }).count;

  // ── Cron Jobs ──
  let cronJobs: { id: string; name: string; enabled: boolean; schedule: string; nextRun: string }[] = [];
  try {
    const cronOut = safeExec("openclaw cron list --json 2>/dev/null");
    if (cronOut) {
      const crons = JSON.parse(cronOut);
      cronJobs = (crons || []).map((c: Record<string, unknown>) => ({
        id: (c.id as string || "").slice(0, 8),
        name: c.name as string || "unnamed",
        enabled: c.enabled as boolean ?? true,
        schedule: (c.schedule as Record<string, string>)?.expr || "?",
        nextRun: c.state && (c.state as Record<string, number>).nextRunAtMs
          ? new Date((c.state as Record<string, number>).nextRunAtMs).toISOString()
          : "?",
      }));
    }
  } catch { /* ignore */ }

  // ── DB sizes ──
  const dbDir = path.join(workspace, "db");
  let dbFiles: { name: string; size: string }[] = [];
  if (fs.existsSync(dbDir)) {
    dbFiles = fs.readdirSync(dbDir)
      .filter((f) => f.endsWith(".db"))
      .map((f) => {
        const size = fs.statSync(path.join(dbDir, f)).size;
        return {
          name: f,
          size: size < 1024 * 1024
            ? `${(size / 1024).toFixed(0)}KB`
            : `${(size / (1024 * 1024)).toFixed(1)}MB`,
        };
      });
  }
  // Add tasks.db
  const tasksDbPath = path.join(workspace, "db", "tasks.db");
  if (fs.existsSync(tasksDbPath)) {
    const size = fs.statSync(tasksDbPath).size;
    dbFiles.unshift({
      name: "tasks.db",
      size: size < 1024 * 1024
        ? `${(size / 1024).toFixed(0)}KB`
        : `${(size / (1024 * 1024)).toFixed(1)}MB`,
    });
  }

  // ── Workspace size ──
  const workspaceSize = safeExec(`du -sh ${workspace} 2>/dev/null | cut -f1`);

  // ── Overall security status ──
  let securityStatus: "healthy" | "warning" | "critical" = "healthy";
  const alerts: string[] = [];

  if (securityUpdates > 0) { securityStatus = "critical"; alerts.push(`${securityUpdates} security updates pending`); }
  if (disk.percent > 85) { securityStatus = "critical"; alerts.push(`Disk at ${disk.percent}%`); }
  else if (disk.percent > 70) { if (securityStatus !== "critical") securityStatus = "warning"; alerts.push(`Disk at ${disk.percent}%`); }
  if (memUnit === "Gi" && memAvailGB < 1 || memUnit === "Mi") { securityStatus = "critical"; alerts.push(`Low memory: ${memory.available} available`); }
  else if (memUnit === "Gi" && memAvailGB < 2) { if (securityStatus !== "critical") securityStatus = "warning"; alerts.push(`Memory: ${memory.available} available`); }
  if (services.some((s) => s.status !== "active")) { securityStatus = "critical"; alerts.push(`Service down: ${services.filter((s) => s.status !== "active").map((s) => s.name).join(", ")}`); }
  if (!tsConnected) { securityStatus = "critical"; alerts.push("Tailscale disconnected"); }
  if (unexpectedPorts.length > 0) { securityStatus = "critical"; alerts.push(`${unexpectedPorts.length} unexpected port(s) open`); }
  if (!secretsOk) { securityStatus = "critical"; alerts.push("Secret file permissions incorrect"); }
  if (load > 4) { securityStatus = "critical"; alerts.push(`High load: ${load}`); }
  else if (load > 2) { if (securityStatus !== "critical") securityStatus = "warning"; alerts.push(`Elevated load: ${load}`); }
  if (pendingUpdates > 10) { if (securityStatus !== "critical") securityStatus = "warning"; alerts.push(`${pendingUpdates} pending updates`); }
  if (!versionUpToDate && currentVersion && latestVersion) { if (securityStatus !== "critical") securityStatus = "warning"; alerts.push(`OpenClaw update available: ${latestVersion}`); }
  if (overdue > 0) alerts.push(`${overdue} overdue tasks`);
  if (blocked > 0) alerts.push(`${blocked} blocked tasks`);

  return NextResponse.json({
    infrastructure: {
      disk,
      memory,
      load,
      uptime: uptimeStr,
      workspaceSize,
    },
    services,
    tailscale: { connected: tsConnected, status: tsStatus },
    ports: { all: ports, unexpected: unexpectedPorts },
    updates: { pending: pendingUpdates, security: securityUpdates },
    openclaw: { current: currentVersion, latest: latestVersion, upToDate: versionUpToDate },
    secrets: { ok: secretsOk, files: secretFiles },
    memoryMd: { size: memoryMdSize, limit: memoryMdLimit, percent: memoryMdPercent },
    securityLogs,
    cronJobs,
    databases: dbFiles,
    alerts,
    securityStatus,
    taskAlerts: { overdue, blocked, p1Open },
  });
}
