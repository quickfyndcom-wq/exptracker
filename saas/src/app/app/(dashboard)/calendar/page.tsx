"use client";

import { useEffect, useState } from "react";
import { format } from "date-fns";
import { ModuleScaffold, money } from "@/components/client/ModuleScaffold";

type CalendarData = {
  date: string;
  bills: { id: string; amountMinor: number; currency: string; status: string; rule: { name: string } }[];
  loanInstallments: { id: string; totalMinor: number; status: string; loan: { name: string; currency: string } }[];
  income: { id: string; amountMinor: number; currency: string; status: string; salarySchedule?: { employer: string } | null }[];
};

export default function CalendarPage() {
  const [date, setDate] = useState(format(new Date(), "yyyy-MM-dd"));
  const [data, setData] = useState<CalendarData | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    void (async () => {
      const res = await fetch(`/api/client/calendar?date=${new Date(date).toISOString()}`);
      const json = await res.json();
      if (!res.ok) setError(json.error || "Failed");
      else setData(json);
    })();
  }, [date]);

  return (
    <ModuleScaffold title="Calendar" subtitle="Bills, salary, and EMI dues by day">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="panel p-5 max-w-md">
        <label className="text-sm font-semibold text-[var(--muted)]">Date</label>
        <input
          className="input mt-1"
          type="date"
          value={date}
          onChange={(e) => setDate(e.target.value)}
        />
      </div>

      <div className="grid md:grid-cols-3 gap-4">
        <div className="panel p-5 space-y-2">
          <h2 className="font-bold">Bills</h2>
          {(data?.bills || []).map((b) => (
            <div key={b.id} className="flex justify-between text-sm">
              <span>{b.rule.name}</span>
              <span className="font-semibold">{money(b.amountMinor, b.currency)}</span>
            </div>
          ))}
          {(data?.bills || []).length === 0 ? <p className="text-sm text-[var(--muted)]">None</p> : null}
        </div>
        <div className="panel p-5 space-y-2">
          <h2 className="font-bold">Loan EMIs</h2>
          {(data?.loanInstallments || []).map((i) => (
            <div key={i.id} className="flex justify-between text-sm">
              <span>{i.loan.name}</span>
              <span className="font-semibold">{money(i.totalMinor, i.loan.currency)}</span>
            </div>
          ))}
          {(data?.loanInstallments || []).length === 0 ? <p className="text-sm text-[var(--muted)]">None</p> : null}
        </div>
        <div className="panel p-5 space-y-2">
          <h2 className="font-bold">Income</h2>
          {(data?.income || []).map((i) => (
            <div key={i.id} className="flex justify-between text-sm">
              <span>{i.salarySchedule?.employer || "Income"} · {i.status}</span>
              <span className="font-semibold">{money(i.amountMinor, i.currency)}</span>
            </div>
          ))}
          {(data?.income || []).length === 0 ? <p className="text-sm text-[var(--muted)]">None</p> : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
