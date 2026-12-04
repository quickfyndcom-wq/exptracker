"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { ModuleScaffold, money } from "@/components/client/ModuleScaffold";

type Summary = {
  loanOutstandingMinor: number;
  cardOutstandingMinor: number;
  borrowedMinor: number;
  lentMinor: number;
  totalLiabilityMinor: number;
};

export default function DebtHubPage() {
  const [summary, setSummary] = useState<Summary | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    void (async () => {
      const res = await fetch("/api/client/debt-summary");
      const data = await res.json();
      if (!res.ok) setError(data.error || "Failed");
      else setSummary(data);
    })();
  }, []);

  return (
    <ModuleScaffold title="Debt hub" subtitle="Loans, cards, and personal debts">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid md:grid-cols-2 xl:grid-cols-4 gap-4">
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Total liability</div>
          <div className="display text-3xl mt-2">
            {money(summary?.totalLiabilityMinor ?? 0)}
          </div>
        </div>
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Loans</div>
          <div className="display text-3xl mt-2">
            {money(summary?.loanOutstandingMinor ?? 0)}
          </div>
        </div>
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Cards</div>
          <div className="display text-3xl mt-2">
            {money(summary?.cardOutstandingMinor ?? 0)}
          </div>
        </div>
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Borrowed</div>
          <div className="display text-3xl mt-2">{money(summary?.borrowedMinor ?? 0)}</div>
          <div className="text-xs text-[var(--muted)] mt-1">
            Lent {money(summary?.lentMinor ?? 0)}
          </div>
        </div>
      </div>

      <div className="grid md:grid-cols-3 gap-4">
        {[
          { href: "/app/loans", label: "Loans & EMI", hint: "Schedules & pay" },
          { href: "/app/credit-cards", label: "Credit cards", hint: "Limits & repay" },
          { href: "/app/debts", label: "Borrowed & lent", hint: "People" },
        ].map((l) => (
          <Link key={l.href} href={l.href} className="panel p-5 hover:opacity-90 transition">
            <div className="text-xs uppercase tracking-wider text-[var(--muted)]">{l.hint}</div>
            <div className="font-bold text-lg mt-1">{l.label}</div>
          </Link>
        ))}
      </div>
    </ModuleScaffold>
  );
}
