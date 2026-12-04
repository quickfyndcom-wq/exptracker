"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = { id: string; name: string };
type Goal = {
  id: string;
  name: string;
  targetMinor: number;
  savedMinor: number;
  currency: string;
  wallet?: Wallet | null;
};

export default function SavingsPage() {
  const [rows, setRows] = useState<Goal[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: "",
    target: 0,
    walletId: "",
    currency: "AED",
  });
  const [contrib, setContrib] = useState({ goalId: "", amount: 0, walletId: "" });

  async function load() {
    const [gRes, wRes] = await Promise.all([
      fetch("/api/client/savings-goals"),
      fetch("/api/client/wallets"),
    ]);
    const gData = await gRes.json();
    const wData = await wRes.json();
    if (!gRes.ok) setError(gData.error || "Failed");
    else setRows(gData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/savings-goals", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        ...form,
        walletId: form.walletId || undefined,
      }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setForm({ name: "", target: 0, walletId: "", currency: "AED" });
    await load();
  }

  async function onContribute(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/savings-goals/contribute", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        goalId: contrib.goalId,
        amount: contrib.amount,
        walletId: contrib.walletId || undefined,
      }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setContrib({ goalId: "", amount: 0, walletId: "" });
    await load();
  }

  return (
    <ModuleScaffold title="Savings" subtitle="Goals tracked separately from bank balances">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <div className="space-y-5">
          <FormCard title="New goal" onSubmit={onSubmit} saving={saving}>
            <Field label="Name">
              <input
                className="input"
                value={form.name}
                onChange={(e) => setForm({ ...form, name: e.target.value })}
                required
              />
            </Field>
            <Field label="Target">
              <input
                className="input"
                type="number"
                step="0.01"
                value={form.target}
                onChange={(e) => setForm({ ...form, target: Number(e.target.value) })}
                required
              />
            </Field>
            <Field label="Linked wallet">
              <select
                className="input"
                value={form.walletId}
                onChange={(e) => setForm({ ...form, walletId: e.target.value })}
              >
                <option value="">Optional</option>
                {wallets.map((w) => (
                  <option key={w.id} value={w.id}>
                    {w.name}
                  </option>
                ))}
              </select>
            </Field>
          </FormCard>

          <FormCard title="Contribute" onSubmit={onContribute} saving={saving} submitLabel="Contribute">
            <Field label="Goal">
              <select
                className="input"
                value={contrib.goalId}
                onChange={(e) => setContrib({ ...contrib, goalId: e.target.value })}
                required
              >
                <option value="">Select goal</option>
                {rows.map((g) => (
                  <option key={g.id} value={g.id}>
                    {g.name}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Amount">
              <input
                className="input"
                type="number"
                step="0.01"
                value={contrib.amount}
                onChange={(e) => setContrib({ ...contrib, amount: Number(e.target.value) })}
                required
              />
            </Field>
            <Field label="From wallet">
              <select
                className="input"
                value={contrib.walletId}
                onChange={(e) => setContrib({ ...contrib, walletId: e.target.value })}
              >
                <option value="">Goal default</option>
                {wallets.map((w) => (
                  <option key={w.id} value={w.id}>
                    {w.name}
                  </option>
                ))}
              </select>
            </Field>
          </FormCard>
        </div>

        <div className="space-y-3">
          {rows.map((g) => {
            const pct = g.targetMinor > 0 ? Math.round((g.savedMinor / g.targetMinor) * 100) : 0;
            return (
              <div key={g.id} className="panel p-5">
                <div className="flex justify-between">
                  <div className="font-semibold">{g.name}</div>
                  <div className="font-bold">{money(g.savedMinor, g.currency)}</div>
                </div>
                <div className="text-xs text-[var(--muted)] mt-1">
                  Target {money(g.targetMinor, g.currency)} · {pct}%
                </div>
                <div className="mt-3 h-2 rounded-full bg-[var(--wash)] overflow-hidden">
                  <div
                    className="h-full rounded-full bg-[var(--brand)]"
                    style={{ width: `${Math.min(pct, 100)}%` }}
                  />
                </div>
              </div>
            );
          })}
          {rows.length === 0 ? (
            <p className="text-sm text-[var(--muted)] panel p-5">No savings goals yet.</p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
