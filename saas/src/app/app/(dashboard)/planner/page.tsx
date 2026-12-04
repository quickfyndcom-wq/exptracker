"use client";

import { FormEvent, useEffect, useState } from "react";
import { format } from "date-fns";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Allocation = {
  id: string;
  kind: string;
  label: string;
  amountMinor: number;
  currency: string;
};

const KINDS = [
  { value: "income", label: "Expected income" },
  { value: "fixed", label: "Fixed commitments" },
  { value: "variable", label: "Variable budget" },
  { value: "savings", label: "Savings allocation" },
];

export default function PlannerPage() {
  const monthKey = format(new Date(), "yyyy-MM");
  const [allocations, setAllocations] = useState<Allocation[]>([]);
  const [totals, setTotals] = useState<Record<string, number>>({});
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({ kind: "income", amount: 0, label: "" });

  async function load() {
    const res = await fetch(`/api/client/planner?monthKey=${monthKey}`);
    const data = await res.json();
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setAllocations(data.allocations);
    setTotals(data.totals || {});
  }

  useEffect(() => {
    void load();
    // eslint-disable-next-line react-hooks/exhaustive-deps -- reload when month changes
  }, [monthKey]);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/planner", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ ...form, monthKey }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setForm({ kind: "income", amount: 0, label: "" });
    await load();
  }

  const income = totals.income || 0;
  const committed = (totals.fixed || 0) + (totals.variable || 0) + (totals.savings || 0);
  const unallocated = income - committed;

  return (
    <ModuleScaffold title="Planner" subtitle={`Monthly allocation · ${monthKey}`}>
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid md:grid-cols-3 gap-4">
        <div className="panel p-4">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Income</div>
          <div className="display text-2xl mt-1">{money(income)}</div>
        </div>
        <div className="panel p-4">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Allocated</div>
          <div className="display text-2xl mt-1">{money(committed)}</div>
        </div>
        <div className="panel p-4">
          <div className="text-xs uppercase tracking-wider text-[var(--muted)]">Unallocated</div>
          <div
            className="display text-2xl mt-1"
            style={{ color: unallocated < 0 ? "var(--danger)" : undefined }}
          >
            {money(unallocated)}
          </div>
        </div>
      </div>

      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Set allocation" onSubmit={onSubmit} saving={saving}>
          <Field label="Kind">
            <select
              className="input"
              value={form.kind}
              onChange={(e) => setForm({ ...form, kind: e.target.value })}
            >
              {KINDS.map((k) => (
                <option key={k.value} value={k.value}>
                  {k.label}
                </option>
              ))}
            </select>
          </Field>
          <Field label="Label (optional)">
            <input
              className="input"
              value={form.label}
              onChange={(e) => setForm({ ...form, label: e.target.value })}
            />
          </Field>
          <Field label="Amount">
            <input
              className="input"
              type="number"
              step="0.01"
              value={form.amount}
              onChange={(e) => setForm({ ...form, amount: Number(e.target.value) })}
            />
          </Field>
        </FormCard>

        <div className="panel p-5 space-y-3">
          <h2 className="font-bold text-lg">This month</h2>
          {allocations.map((a) => (
            <div key={a.id} className="flex justify-between border-b border-[var(--line)] py-2">
              <div>
                <div className="font-semibold capitalize">{a.kind}</div>
                {a.label ? <div className="text-xs text-[var(--muted)]">{a.label}</div> : null}
              </div>
              <div className="font-bold">{money(a.amountMinor, a.currency)}</div>
            </div>
          ))}
          {allocations.length === 0 ? (
            <p className="text-sm text-[var(--muted)]">No allocations yet.</p>
          ) : null}
          {unallocated < 0 ? (
            <p className="text-sm text-[var(--danger)]">Over-allocated for this month.</p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
