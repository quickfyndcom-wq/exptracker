"use client";

import { useMounted } from "@/hooks/useMounted";
import { AdminShell } from "@/components/AdminShell";

/** Same mount gate as client dashboard — avoids extension-injected hydration noise. */
export function ClientOnlyAdminShell({
  children,
  adminName,
}: {
  children: React.ReactNode;
  adminName: string;
}) {
  const mounted = useMounted();

  if (!mounted) {
    return (
      <div
        className="min-h-screen grid place-items-center text-sm font-semibold text-[var(--muted)]"
        suppressHydrationWarning
      >
        Loading admin…
      </div>
    );
  }

  return <AdminShell adminName={adminName}>{children}</AdminShell>;
}
