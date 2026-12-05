"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Category = { id: string; name: string };
type Budget = {
  id: string;
  name: string;
  limitMinor: number;
  spentMinor: number;
  remainingMinor: number;
  currency: string;
  category?: Category | null;
};

export default function BudgetsPage() {
  const [rows, setRows] = useState<Budget[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: "",
    limit: 0,
    categoryId: "",
    currency: "AED",
  });

  async function load() {
    const [bRes, cRes] = await Promise.all([
      fetch("/api/client/budgets"),
      fetch("/api/client/categories"),
    ]);
    const bData = await bRes.json();
    const cData = await cRes.json();
    if (!bRes.ok) setError(bData.error || "Failed");
    else setRows(bData);
    if (cRes.ok) setCategories(cData.filter((c: Category & { kind: string }) => c.kind === "expense" || !("kind" in c)));
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/budgets", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        ...form,
        categoryId: form.categoryId || undefined,
      }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setForm({ name: "", limit: 0, categoryId: "", currency: "AED" });
    await load();
  }

  return (
    <ModuleScaffold
      title="Budgets"
      subtitle="Set a monthly spending limit — track spent vs remaining from expenses"
    >
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Monthly limit / budget" onSubmit={onSubmit} saving={saving}>
          <p className="text-sm text-[var(--muted)] -mt-1 mb-2">
            Leave category empty for an overall monthly limit. Spent and remaining update from logged expenses.
          </p>
          <Field label="Name">
            <input
              className="input"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              placeholder="Monthly limit"
              required
            />
          </Field>
          <Field label="Monthly limit amount">
            <input
              className="input"
              type="number"
              step="0.01"
              value={form.limit}
              onChange={(e) => setForm({ ...form, limit: Number(e.target.value) })}
              required
            />
          </Field>
          <Field label="Category (optional)">
            <select
              className="input"
              value={form.categoryId}
              onChange={(e) => setForm({ ...form, categoryId: e.target.value })}
            >
              <option value="">All expenses (monthly limit)</option>
              {categories.map((c) => (
                <option key={c.id} value={c.id}>
                  {c.name}
                </option>
              ))}
            </select>
          </Field>
        </FormCard>

        <div className="space-y-3">
          {rows.map((b) => {
            const pct = b.limitMinor > 0 ? Math.round((b.spentMinor / b.limitMinor) * 100) : 0;
            const alert =
              pct >= 100 ? "var(--danger)" : pct >= 90 ? "#E25C4A" : pct >= 75 ? "#F4B860" : "var(--brand)";
            return (
              <div key={b.id} className="panel p-5">
                <div className="flex justify-between gap-3">
                  <div>
                    <div className="font-semibold">{b.name}</div>
                    <div className="text-xs text-[var(--muted)]">
                      {b.category?.name || "All expenses"} · {pct}% used
                    </div>
                  </div>
                  <div className="text-right">
                    <div className="font-bold">{money(b.spentMinor, b.currency)}</div>
                    <div className="text-xs text-[var(--muted)]">
                      of {money(b.limitMinor, b.currency)}
                    </div>
                  </div>
                </div>
                <div className="mt-3 h-2 rounded-full bg-[var(--wash)] overflow-hidden">
                  <div
                    className="h-full rounded-full"
                    style={{ width: `${Math.min(pct, 100)}%`, background: alert }}
                  />
                </div>
                <div className="mt-2 text-sm text-[var(--muted)]">
                  Remaining {money(Math.max(0, b.remainingMinor), b.currency)}
                </div>
              </div>
            );
          })}
          {rows.length === 0 ? (
            <p className="text-sm text-[var(--muted)] panel p-5">No budgets yet.</p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
