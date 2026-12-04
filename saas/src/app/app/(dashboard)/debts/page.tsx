"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Debt = {
  id: string;
  counterparty: string;
  direction: string;
  principalMinor: number;
  outstandingMinor: number;
  currency: string;
  status: string;
};

export default function PersonalDebtsPage() {
  const [rows, setRows] = useState<Debt[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    counterparty: "",
    direction: "borrowed",
    principal: 0,
  });

  async function load() {
    const res = await fetch("/api/client/personal-debts");
    const data = await res.json();
    if (!res.ok) setError(data.error || "Failed");
    else setRows(data);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/personal-debts", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(form),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setForm({ counterparty: "", direction: "borrowed", principal: 0 });
    await load();
  }

  async function repay(debtId: string, amountMinor: number) {
    const amount = amountMinor / 100;
    setSaving(true);
    const res = await fetch("/api/client/personal-debts/repay", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ debtId, amount }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    await load();
  }

  return (
    <ModuleScaffold title="Borrowed & lent" subtitle="Informal personal debts">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add debt" onSubmit={onSubmit} saving={saving}>
          <Field label="Person">
            <input className="input" value={form.counterparty} onChange={(e) => setForm({ ...form, counterparty: e.target.value })} required />
          </Field>
          <Field label="Direction">
            <select className="input" value={form.direction} onChange={(e) => setForm({ ...form, direction: e.target.value })}>
              <option value="borrowed">I borrowed</option>
              <option value="lent">I lent</option>
            </select>
          </Field>
          <Field label="Amount">
            <input className="input" type="number" step="0.01" value={form.principal} onChange={(e) => setForm({ ...form, principal: Number(e.target.value) })} required />
          </Field>
        </FormCard>
        <div className="space-y-3">
          {rows.map((d) => (
            <div key={d.id} className="panel p-5 space-y-2">
              <div className="flex justify-between">
                <div>
                  <div className="font-semibold">{d.counterparty}</div>
                  <div className="text-xs uppercase tracking-wider text-[var(--muted)]">{d.direction} · {d.status}</div>
                </div>
                <div className="font-bold">{money(d.outstandingMinor, d.currency)}</div>
              </div>
              {d.status === "open" ? (
                <button type="button" className="btn btn-secondary text-sm" disabled={saving} onClick={() => void repay(d.id, d.outstandingMinor)}>
                  Mark fully repaid
                </button>
              ) : null}
            </div>
          ))}
          {rows.length === 0 ? <p className="panel p-5 text-sm text-[var(--muted)]">No personal debts yet.</p> : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
