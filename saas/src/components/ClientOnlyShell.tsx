"use client";

import { BrandLogo } from "@/components/BrandLogo";
import { useMounted } from "@/hooks/useMounted";
import { ClientShell } from "@/components/ClientShell";

/**
 * Renders the client dashboard chrome only after mount.
 * Avoids hydration mismatches from browser extensions that inject
 * attributes like `bis_skin_checked` into the SSR HTML before React runs.
 */
export function ClientOnlyShell({
  children,
  userName,
  orgName,
}: {
  children: React.ReactNode;
  userName: string;
  orgName: string;
}) {
  const mounted = useMounted();

  if (!mounted) {
    return (
      <div className="client-app client-boot" suppressHydrationWarning>
        <aside className="client-sidebar">
          <div className="client-side-top">
            <div className="client-product" aria-label="FinTrack">
              <BrandLogo />
            </div>
            <div className="client-org">{orgName}</div>
          </div>
        </aside>
        <main className="client-main">
          <p className="client-boot-msg">Loading…</p>
        </main>
      </div>
    );
  }

  return (
    <ClientShell userName={userName} orgName={orgName}>
      {children}
    </ClientShell>
  );
}
