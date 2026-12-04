"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type IncomeSource = {
  id: string;
  name: string;
  kind: string;
  amountMinor: number;
  currency: string;
};

export default function IncomePage() {
  const [rows, setRows] = useState<IncomeSource[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: "",
    kind: "salary",
    amount: 0,
    currency: "AED",
  });

  async function load() {
    const res = await fetch("/api/client/income-sources");
    const data = await res.json();
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setRows(data);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/income-sources", {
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
    setForm({ name: "", kind: "salary", amount: 0, currency: "AED" });
    await load();
  }

  return (
    <ModuleScaffold title="Income" subtitle="Standing income sources">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add source" onSubmit={onSubmit} saving={saving} submitLabel="Add source">
          <Field label="Name">
            <input
              className="input"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              required
            />
          </Field>
          <Field label="Kind">
            <select
              className="input"
              value={form.kind}
              onChange={(e) => setForm({ ...form, kind: e.target.value })}
            >
              <option value="salary">Salary</option>
              <option value="business">Business</option>
              <option value="freelance">Freelance</option>
              <option value="other">Other</option>
            </select>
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

        <div className="work-panel">
          <h2 className="work-panel-title">Sources</h2>
          {rows.length === 0 ? (
            <p className="text-sm text-[var(--muted)]">No income sources yet.</p>
          ) : (
            rows.map((r) => (
              <div key={r.id} className="flex justify-between gap-3 border-b border-[var(--line)] py-3 last:border-0">
                <div>
                  <div className="font-semibold text-sm">{r.name}</div>
                  <div className="text-xs text-[var(--muted)]">{r.kind}</div>
                </div>
                <div className="display text-sm">{money(r.amountMinor, r.currency)}</div>
              </div>
            ))
          )}
        </div>
      </div>
    </ModuleScaffold>
  );
}
