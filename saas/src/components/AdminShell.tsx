"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";

const links = [
  { href: "/admin", label: "Overview", hint: "Pulse" },
  { href: "/admin/clients", label: "Clients", hint: "Orgs" },
  { href: "/admin/plans", label: "Plans", hint: "Pricing" },
  { href: "/admin/licenses", label: "Licenses", hint: "Keys" },
];

export function AdminShell({
  children,
  adminName,
}: {
  children: React.ReactNode;
  adminName: string;
}) {
  const pathname = usePathname();
  const router = useRouter();

  async function logout() {
    await fetch("/api/auth/logout", { method: "POST" });
    router.push("/login");
    router.refresh();
  }

  return (
    <div
      className="admin-grid min-h-screen"
      style={{
        display: "grid",
        gridTemplateColumns: "260px 1fr",
        gap: 0,
      }}
    >
      <aside className="admin-sidebar sticky top-0 h-screen p-4">
        <div
          className="h-full flex flex-col rounded-[28px] px-4 py-5"
          style={{ background: "var(--sidebar)", color: "var(--sidebar-ink)" }}
        >
          <div className="px-2 mb-8">
            <BrandLogo onDark />
            <div className="text-[11px] uppercase tracking-[0.18em] text-[rgba(215,235,230,0.55)] mt-2">
              Super admin
            </div>
          </div>

          <nav className="admin-nav flex flex-col gap-1.5 flex-1">
            {links.map((l) => {
              const active =
                l.href === "/admin"
                  ? pathname === "/admin"
                  : pathname.startsWith(l.href);
              return (
                <Link
                  key={l.href}
                  href={l.href}
                  className={`nav-link ${active ? "active" : ""}`}
                >
                  <span
                    className="text-[10px] uppercase tracking-[0.14em] opacity-60 w-12"
                    style={{ fontWeight: 800 }}
                  >
                    {l.hint}
                  </span>
                  <span>{l.label}</span>
                </Link>
              );
            })}
          </nav>

          <div className="mt-6 rounded-2xl p-3 bg-white/5 border border-white/10">
            <p className="text-xs text-[rgba(215,235,230,0.55)] mb-1">Signed in</p>
            <p className="text-sm font-bold text-white truncate">{adminName}</p>
            <button
              className="btn btn-ghost mt-3 w-full text-sm"
              style={{
                background: "rgba(255,255,255,0.06)",
                borderColor: "rgba(255,255,255,0.1)",
                color: "white",
              }}
              onClick={logout}
            >
              Logout
            </button>
          </div>
        </div>
      </aside>

      <main className="px-4 py-5 md:px-8 md:py-7 max-w-[1200px] w-full">
        {children}
      </main>
    </div>
  );
}
