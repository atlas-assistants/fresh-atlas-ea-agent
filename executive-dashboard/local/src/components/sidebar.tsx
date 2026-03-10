"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useSession, signOut } from "next-auth/react";
import { theme, hexToRgba } from "@/lib/theme";

const nav = [
  { href: "/home", label: "Home", icon: "🏠" },
  { href: "/", label: "Tasks", icon: "📋" },
  { href: "/reports", label: "Reports", icon: "📰" },
  { href: "/calendar", label: "Calendar", icon: "📅" },
  { href: "/meetings", label: "Meetings", icon: "🎯" },
  { href: "/brain", label: "Second Brain", icon: "🧠" },
  { href: "/skills", label: "Skills", icon: "⚡" },
  { href: "/memory", label: "Memory", icon: "💾" },
  { href: "/status", label: "Status", icon: "📊" },
];

export function Sidebar() {
  const pathname = usePathname();
  const { data: session } = useSession();

  return (
    <aside className="w-56 glass-strong flex flex-col border-r border-[rgba(182,117,245,0.1)]">
      <div className="p-5 border-b border-[rgba(182,117,245,0.1)]">
        <h1 className="text-base font-bold tracking-tight gradient-text" style={{fontFamily: "var(--font-montserrat)"}}>
          {theme.appName}
        </h1>
        <p className="text-[11px] text-[rgba(240,238,255,0.3)] mt-1 tracking-widest uppercase font-medium">{theme.orgName}</p>
      </div>
      <nav className="flex-1 p-3 space-y-1">
        {nav.map((item) => {
          const active = pathname === item.href;
          return (
            <Link
              key={item.href}
              href={item.href}
              className={`flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all duration-200 ${
                active
                  ? "bg-[rgba(182,117,245,0.12)] text-[#B675F5] glow-lavender border border-[rgba(182,117,245,0.2)]"
                  : "text-[rgba(240,238,255,0.45)] hover:text-[#F0EEFF] hover:bg-[rgba(182,117,245,0.06)]"
              }`}
            >
              <span className="text-base">{item.icon}</span>
              <span>{item.label}</span>
            </Link>
          );
        })}
      </nav>
      <div className="p-4 border-t border-[rgba(182,117,245,0.1)] space-y-3">
        <div className="flex items-center gap-2">
          <div className="w-1.5 h-1.5 rounded-full bg-[#07BEB8] glow-teal"></div>
          <p className="text-[11px] text-[rgba(240,238,255,0.3)] tracking-wide font-medium">Online</p>
        </div>
        {session?.user && (
          <div className="flex items-center justify-between">
            <p className="text-[11px] text-[rgba(240,238,255,0.45)] truncate">{session.user.name || session.user.email}</p>
            <button
              onClick={() => signOut({ callbackUrl: "/login" })}
              className="text-[11px] text-[rgba(240,238,255,0.25)] hover:text-[#ff6680] transition-colors shrink-0 ml-2"
            >
              Sign out
            </button>
          </div>
        )}
      </div>
    </aside>
  );
}
