import { NextRequest, NextResponse } from "next/server";
import { getWorkspacePath } from "@/lib/db";
import Database from "better-sqlite3";
import fs from "fs";
import path from "path";

export const dynamic = "force-dynamic";

interface SearchResult {
  source: string; // "memory.md" | "daily:2026-02-28" | "learnings"
  path: string;
  title: string;
  snippet: string;
  line?: number;
  category?: string;
  score: number;
}

function searchFiles(workspace: string, query: string): SearchResult[] {
  const results: SearchResult[] = [];
  const queryLower = query.toLowerCase();
  const terms = queryLower.split(/\s+/).filter(Boolean);

  // Search MEMORY.md
  const memoryPath = path.join(workspace, "MEMORY.md");
  if (fs.existsSync(memoryPath)) {
    const content = fs.readFileSync(memoryPath, "utf-8");
    const lines = content.split("\n");
    let currentSection = "MEMORY.md";
    for (let i = 0; i < lines.length; i++) {
      if (lines[i].startsWith("## ")) currentSection = lines[i].replace("## ", "");
      if (terms.some((t) => lines[i].toLowerCase().includes(t))) {
        // Grab context: line before + match + line after
        const start = Math.max(0, i - 1);
        const end = Math.min(lines.length, i + 2);
        const snippet = lines.slice(start, end).join("\n").trim();
        const matchCount = terms.filter((t) => lines[i].toLowerCase().includes(t)).length;
        results.push({
          source: "memory.md",
          path: "MEMORY.md",
          title: `MEMORY.md → ${currentSection}`,
          snippet,
          line: i + 1,
          score: matchCount / terms.length,
        });
      }
    }
  }

  // Search daily logs
  const memoryDir = path.join(workspace, "memory");
  if (fs.existsSync(memoryDir)) {
    const files = fs.readdirSync(memoryDir).filter((f) => f.endsWith(".md")).sort().reverse();
    for (const file of files) {
      const filePath = path.join(memoryDir, file);
      const content = fs.readFileSync(filePath, "utf-8");
      const lines = content.split("\n");
      const date = file.replace(".md", "");
      let currentSection = date;

      for (let i = 0; i < lines.length; i++) {
        if (lines[i].startsWith("## ")) currentSection = lines[i].replace("## ", "").trim();
        if (terms.some((t) => lines[i].toLowerCase().includes(t))) {
          const start = Math.max(0, i - 1);
          const end = Math.min(lines.length, i + 2);
          const snippet = lines.slice(start, end).join("\n").trim();
          const matchCount = terms.filter((t) => lines[i].toLowerCase().includes(t)).length;
          results.push({
            source: `daily:${date}`,
            path: `memory/${file}`,
            title: `${date} → ${currentSection}`,
            snippet,
            line: i + 1,
            score: matchCount / terms.length,
          });
        }
      }
    }
  }

  return results;
}

function searchLearnings(workspace: string, query: string): SearchResult[] {
  const dbPath = path.join(workspace, "db", "learnings.db");
  if (!fs.existsSync(dbPath)) return [];

  try {
    const db = new Database(dbPath, { readonly: true });
    // FTS5 search
    const rows = db
      .prepare(
        `SELECT l.id, l.category, l.title, l.content, l.source, l.created_at,
                rank
         FROM learnings_fts fts
         JOIN learnings l ON l.id = fts.rowid
         WHERE learnings_fts MATCH ?
         ORDER BY rank
         LIMIT 20`
      )
      .all(query) as {
        id: number; category: string; title: string; content: string;
        source: string; created_at: string; rank: number;
      }[];
    db.close();

    return rows.map((r) => ({
      source: "learnings",
      path: "db/learnings.db",
      title: `${r.category}: ${r.title}`,
      snippet: r.content.length > 200 ? r.content.slice(0, 200) + "…" : r.content,
      category: r.category,
      score: Math.min(1, Math.abs(r.rank) / 10),
    }));
  } catch {
    return [];
  }
}

export function GET(req: NextRequest) {
  const query = req.nextUrl.searchParams.get("q");
  if (!query || query.trim().length < 2) {
    return NextResponse.json({ results: [], query: "" });
  }

  const workspace = getWorkspacePath();
  const fileResults = searchFiles(workspace, query.trim());
  const learningResults = searchLearnings(workspace, query.trim());

  // Combine, deduplicate by snippet similarity, sort by score
  const all = [...learningResults, ...fileResults]
    .sort((a, b) => b.score - a.score)
    .slice(0, 30);

  return NextResponse.json({ results: all, query: query.trim() });
}
