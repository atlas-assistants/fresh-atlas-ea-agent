"use client";

import { useEffect, useState, useCallback } from "react";
import { Badge } from "@/components/ui/badge";
import { MarkdownViewer } from "@/components/markdown-viewer";

interface MemoryFile {
  name: string;
  date: string;
  path: string;
  size: number;
  modified: string;
}

interface MemoryMd {
  path: string;
  size: number;
  modified: string;
  sizeLimit: number;
  percentUsed: number;
}

interface SearchResult {
  source: string;
  path: string;
  title: string;
  snippet: string;
  line?: number;
  category?: string;
  score: number;
}

function formatSize(bytes: number): string {
  if (bytes < 1024) return `${bytes}B`;
  return `${(bytes / 1024).toFixed(1)}KB`;
}

function formatDate(dateStr: string): string {
  const d = new Date(dateStr + "T00:00:00");
  return d.toLocaleDateString("en-US", { weekday: "short", month: "short", day: "numeric", year: "numeric" });
}

const SOURCE_STYLES: Record<string, { label: string; color: string; bg: string }> = {
  "memory.md": { label: "MEMORY", color: "#07BEB8", bg: "rgba(7,190,184,0.1)" },
  learnings: { label: "LEARNING", color: "#B675F5", bg: "rgba(182,117,245,0.1)" },
  daily: { label: "LOG", color: "#5C70FF", bg: "rgba(92,112,255,0.1)" },
};

function getSourceStyle(source: string) {
  if (source === "memory.md") return SOURCE_STYLES["memory.md"];
  if (source === "learnings") return SOURCE_STYLES.learnings;
  return SOURCE_STYLES.daily;
}

export default function MemoryPage() {
  const [dailyLogs, setDailyLogs] = useState<MemoryFile[]>([]);
  const [memoryMd, setMemoryMd] = useState<MemoryMd | null>(null);
  const [selectedPath, setSelectedPath] = useState<string | null>(null);
  const [content, setContent] = useState("");
  const [searchQuery, setSearchQuery] = useState("");
  const [searchResults, setSearchResults] = useState<SearchResult[]>([]);
  const [isSearching, setIsSearching] = useState(false);
  const [searchMode, setSearchMode] = useState(false);

  const fetchMemory = useCallback(() => {
    fetch("/api/memory").then((r) => r.json()).then((data) => {
      setDailyLogs(data.dailyLogs);
      setMemoryMd(data.memoryMd);
    });
  }, []);

  useEffect(() => { fetchMemory(); }, [fetchMemory]);

  const openFile = async (filePath: string) => {
    setSearchMode(false);
    const res = await fetch(`/api/memory/file?path=${encodeURIComponent(filePath)}`);
    const data = await res.json();
    setContent(data.content);
    setSelectedPath(filePath);
  };

  const doSearch = async () => {
    if (searchQuery.trim().length < 2) return;
    setIsSearching(true);
    setSearchMode(true);
    setSelectedPath(null);
    try {
      const res = await fetch(`/api/memory/search?q=${encodeURIComponent(searchQuery.trim())}`);
      const data = await res.json();
      setSearchResults(data.results);
    } finally {
      setIsSearching(false);
    }
  };

  const checkpoints = content.match(/## Checkpoint .+/g) || [];

  return (
    <div className="flex gap-6 h-[calc(100vh-3rem)]">
      {/* Sidebar */}
      <div className="w-72 flex flex-col min-h-0">
        <h1 className="text-2xl font-bold gradient-text mb-4" style={{ fontFamily: "var(--font-heading)" }}>Memory</h1>

        {/* Search */}
        <div className="mb-4">
          <div className="flex gap-2">
            <input
              type="text"
              placeholder="Search memory..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              onKeyDown={(e) => e.key === "Enter" && doSearch()}
              className="flex-1 glass rounded-lg px-3 py-2 text-sm text-[rgba(251,254,247,0.7)] placeholder:text-[rgba(240,238,255,0.2)] focus:outline-none focus:ring-1 focus:ring-[#5C70FF]"
            />
            <button
              onClick={doSearch}
              disabled={isSearching || searchQuery.trim().length < 2}
              className="glass rounded-lg px-3 py-2 text-sm text-[#07BEB8] hover:bg-[rgba(7,190,184,0.08)] transition-colors disabled:opacity-30"
            >
              🔍
            </button>
          </div>
        </div>

        {/* MEMORY.md Status */}
        {memoryMd && (
          <button
            className={`w-full text-left mb-3 glass-card rounded-xl p-3 transition-colors ${
              selectedPath === "MEMORY.md" ? "ring-1 ring-[#07BEB8]/30" : ""
            }`}
            onClick={() => openFile("MEMORY.md")}
          >
            <div className="flex items-center justify-between mb-2">
              <span className="text-sm font-semibold text-[#F0EEFF]">📌 MEMORY.md</span>
              <Badge
                variant="outline"
                className={`text-[10px] ${
                  memoryMd.percentUsed > 85
                    ? "text-[#EF4444] border-[rgba(239,68,68,0.3)]"
                    : memoryMd.percentUsed > 60
                    ? "text-[#F5C542] border-[rgba(245,197,66,0.3)]"
                    : "text-[#07BEB8] border-[rgba(7,190,184,0.3)]"
                }`}
              >
                {memoryMd.percentUsed}%
              </Badge>
            </div>
            <div className="w-full bg-[rgba(240,238,255,0.06)] rounded-full h-1.5">
              <div
                className="h-1.5 rounded-full transition-all"
                style={{
                  width: `${Math.min(memoryMd.percentUsed, 100)}%`,
                  backgroundColor:
                    memoryMd.percentUsed > 85 ? "#EF4444" : memoryMd.percentUsed > 60 ? "#F5C542" : "#07BEB8",
                }}
              />
            </div>
            <p className="text-[10px] text-[rgba(240,238,255,0.25)] mt-1">
              {formatSize(memoryMd.size)} / {formatSize(memoryMd.sizeLimit)}
            </p>
          </button>
        )}

        {/* Daily Logs */}
        <span className="text-xs font-semibold text-[rgba(240,238,255,0.3)] uppercase tracking-wider mb-2 px-1">Daily Logs</span>
        <div className="flex-1 overflow-auto space-y-1">
          {dailyLogs.map((log) => (
            <button
              key={log.path}
              onClick={() => openFile(log.path)}
              className={`w-full text-left px-3 py-2.5 rounded-lg transition-colors ${
                selectedPath === log.path
                  ? "bg-[rgba(92,112,255,0.1)] text-[#F0EEFF]"
                  : "text-[rgba(240,238,255,0.45)] hover:text-[#F0EEFF] hover:bg-[rgba(92,112,255,0.05)]"
              }`}
            >
              <div className="flex items-center justify-between">
                <span className="text-sm">{formatDate(log.date)}</span>
                <span className="text-[10px] text-[rgba(240,238,255,0.2)]">{formatSize(log.size)}</span>
              </div>
            </button>
          ))}
          {dailyLogs.length === 0 && (
            <p className="text-xs text-[rgba(240,238,255,0.2)] px-3 py-2">No logs yet</p>
          )}
        </div>
      </div>

      {/* Content Area */}
      <div className="flex-1 flex flex-col min-h-0">
        {searchMode ? (
          /* Search Results */
          <>
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-semibold text-[#F0EEFF]">
                {isSearching ? "Searching..." : `${searchResults.length} result${searchResults.length !== 1 ? "s" : ""} for "${searchQuery}"`}
              </h2>
              <button
                onClick={() => { setSearchMode(false); setSearchResults([]); setSearchQuery(""); }}
                className="text-xs text-[rgba(240,238,255,0.35)] hover:text-[#07BEB8] transition-colors"
              >
                Clear search
              </button>
            </div>
            <div className="flex-1 overflow-auto space-y-3 pr-1">
              {searchResults.map((result, i) => {
                const style = getSourceStyle(result.source);
                return (
                  <button
                    key={`${result.path}-${result.line}-${i}`}
                    className="w-full text-left glass-card rounded-xl p-4 hover:ring-1 hover:ring-[rgba(92,112,255,0.2)] transition-all"
                    onClick={() => openFile(result.path)}
                  >
                    <div className="flex items-center gap-2 mb-2">
                      <span
                        className="text-[9px] font-bold px-1.5 py-0.5 rounded uppercase tracking-wider"
                        style={{ color: style.color, background: style.bg }}
                      >
                        {style.label}
                      </span>
                      {result.category && (
                        <span className="text-[9px] px-1.5 py-0.5 rounded bg-[rgba(240,238,255,0.04)] text-[rgba(240,238,255,0.35)]">
                          {result.category}
                        </span>
                      )}
                      <span className="text-[11px] text-[rgba(240,238,255,0.5)] flex-1">{result.title}</span>
                      {result.line && (
                        <span className="text-[9px] text-[rgba(240,238,255,0.2)]">L{result.line}</span>
                      )}
                    </div>
                    <pre className="text-[12px] text-[rgba(240,238,255,0.4)] whitespace-pre-wrap font-mono leading-relaxed">
                      {result.snippet}
                    </pre>
                  </button>
                );
              })}
              {!isSearching && searchResults.length === 0 && (
                <div className="text-center py-12">
                  <p className="text-[rgba(240,238,255,0.25)]">No results found</p>
                </div>
              )}
            </div>
          </>
        ) : selectedPath ? (
          /* File Viewer */
          <>
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-3">
                <h2 className="text-lg font-semibold text-[#F0EEFF]">
                  {selectedPath === "MEMORY.md" ? "📌 Long-Term Memory" : `📅 ${selectedPath.replace("memory/", "").replace(".md", "")}`}
                </h2>
                <Badge variant="outline" className="text-[10px] text-[rgba(240,238,255,0.3)] border-[rgba(240,238,255,0.1)]">
                  read-only
                </Badge>
              </div>
              {checkpoints.length > 0 && (
                <span className="text-xs text-[rgba(240,238,255,0.3)]">
                  {checkpoints.length} checkpoint{checkpoints.length !== 1 ? "s" : ""}
                </span>
              )}
            </div>
            <div className="flex-1 glass-card rounded-2xl overflow-auto p-6">
              <MarkdownViewer content={content} />
            </div>
          </>
        ) : (
          /* Empty state */
          <div className="flex-1 flex items-center justify-center">
            <div className="text-center">
              <p className="text-4xl mb-3">💾</p>
              <p className="text-[rgba(240,238,255,0.3)]">Select a log or search memory</p>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
