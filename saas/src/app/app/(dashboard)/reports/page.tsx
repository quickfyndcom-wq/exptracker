"use client";

import { useEffect, useMemo, useState } from "react";
import {
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { format, startOfMonth, subMonths } from "date-fns";
import { ModuleScaffold, money } from "@/components/client/ModuleScaffold";
import { useMounted } from "@/hooks/useMounted";

type Tx = {
  id: string;
  type: string;
  amountMinor: number;
  currency: string;
  occurredAt: string;
  category?: { name: string } | null;
  merchant?: string | null;
};

export default function ReportsPage() {
  const mounted = useMounted();
  const [txs, setTxs] = useState<Tx[]>([]);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    void (async () => {
      const res = await fetch("/api/client/transactions");
      const data = await res.json();
      if (!res.ok) setError(data.error || "Failed");
      else setTxs(data);
    })();
  }, []);

  const monthStart = startOfMonth(new Date());
  const monthTx = txs.filter((t) => new Date(t.occurredAt) >= monthStart);
  const income = monthTx.filter((t) => t.type === "income").reduce((s, t) => s + t.amountMinor, 0);
  const expense = monthTx.filter((t) => t.type === "expense").reduce((s, t) => s + t.amountMinor, 0);

  const trend = useMemo(() => {
    return Array.from({ length: 6 }, (_, i) => {
      const d = subMonths(new Date(), 5 - i);
      const key = format(d, "yyyy-MM");
      const label = format(d, "MMM");
      let inc = 0;
      let exp = 0;
      for (const t of txs) {
        if (format(new Date(t.occurredAt), "yyyy-MM") !== key) continue;
        if (t.type === "income") inc += t.amountMinor / 100;
        if (t.type === "expense") exp += t.amountMinor / 100;
      }
      return { label, income: inc, expense: exp };
    });
  }, [txs]);

  function exportCsv() {
    const lines = [
      "date,type,amount,currency,merchant,category",
      ...monthTx.map((t) =>
        [
          format(new Date(t.occurredAt), "yyyy-MM-dd"),
          t.type,
          (t.amountMinor / 100).toFixed(2),
          t.currency,
          JSON.stringify(t.merchant || ""),
          JSON.stringify(t.category?.name || ""),
        ].join(","),
      ),
    ];
    const blob = new Blob([lines.join("\n")], { type: "text/csv" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `fintrack-${format(new Date(), "yyyy-MM")}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  }

  return (
    <ModuleScaffold
      title="Reports"
      subtitle="Cash flow & export"
      action={
        <button type="button" className="btn btn-primary" onClick={exportCsv}>
          Export CSV
        </button>
      }
    >
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid md:grid-cols-3 gap-4">
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Income</div>
          <div className="display text-3xl mt-2">{money(income)}</div>
        </div>
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Expenses</div>
          <div className="display text-3xl mt-2">{money(expense)}</div>
        </div>
        <div className="panel p-5">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Net</div>
          <div className="display text-3xl mt-2">{money(income - expense)}</div>
        </div>
      </div>

      <div className="panel p-5 h-[360px]">
        <h2 className="font-bold mb-3">6-month cash flow</h2>
        {mounted ? (
          <ResponsiveContainer width="100%" height="90%">
            <BarChart data={trend}>
              <CartesianGrid strokeDasharray="3 3" vertical={false} />
              <XAxis dataKey="label" />
              <YAxis />
              <Tooltip />
              <Bar dataKey="income" fill="#0F9F86" radius={6} />
              <Bar dataKey="expense" fill="#E25C4A" radius={6} />
            </BarChart>
          </ResponsiveContainer>
        ) : (
          <div className="h-full grid place-items-center text-[var(--muted)]">Loading chart…</div>
        )}
      </div>
    </ModuleScaffold>
  );
}
