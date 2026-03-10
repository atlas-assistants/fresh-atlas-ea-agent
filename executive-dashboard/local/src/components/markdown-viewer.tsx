"use client";

import dynamic from "next/dynamic";
import "@uiw/react-md-editor/markdown-editor.css";
import "@uiw/react-markdown-preview/markdown.css";

const MDEditor = dynamic(() => import("@uiw/react-md-editor"), { ssr: false });
const MDPreview = dynamic(
  () => import("@uiw/react-md-editor").then((mod) => mod.default.Markdown),
  { ssr: false }
);

interface ViewerProps {
  content: string;
}

interface EditorProps {
  content: string;
  onChange: (value: string) => void;
}

export function MarkdownViewer({ content }: ViewerProps) {
  return (
    <div data-color-mode="dark" className="w-full max-w-full overflow-hidden">
      <MDPreview source={content} style={{ background: "transparent", padding: 0, maxWidth: "100%", wordBreak: "break-word" }} />
    </div>
  );
}

export function MarkdownEditor({ content, onChange }: EditorProps) {
  return (
    <div data-color-mode="dark">
      <MDEditor
        value={content}
        onChange={(val) => onChange(val || "")}
        height={600}
        preview="live"
        style={{ background: "transparent" }}
      />
    </div>
  );
}
