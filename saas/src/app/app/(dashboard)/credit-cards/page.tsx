"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = { id: string; name: string };
type Card = {
  id: string;
  name: string;
  bankName: string | null;
  creditLimitMinor: number;
  outstandingMinor: number;
  availableMinor?: number;
  utilization?: number;
  currency: string;
};

export default function CreditCardsPage() {
  const [rows, setRows] = useState<Card[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: "",
    bankName: "",
    creditLimit: 0,
    outstanding: 0,
    lastFour: "",
  });
  const [repay, setRepay] = useState({ creditCardId: "", amount: 0, walletId: "" });

  async function load() {
    const [cRes, wRes] = await Promise.all([
      fetch("/api/client/credit-cards"),
      fetch("/api/client/wallets"),
    ]);
    const cData = await cRes.json();
    const wData = await wRes.json();
    if (!cRes.ok) setError(cData.error || "Failed");
    else setRows(cData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/credit-cards", {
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
    setForm({ name: "", bankName: "", creditLimit: 0, outstanding: 0, lastFour: "" });
    await load();
  }

  async function onRepay(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/credit-cards/repay", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(repay),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setRepay({ creditCardId: "", amount: 0, walletId: "" });
    await load();
  }

  return (
    <ModuleScaffold title="Credit cards" subtitle="Limits, utilization, repayments">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <div className="space-y-5">
          <FormCard title="Add card" onSubmit={onSubmit} saving={saving}>
            <Field label="Name"><input className="input" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} required /></Field>
            <Field label="Bank"><input className="input" value={form.bankName} onChange={(e) => setForm({ ...form, bankName: e.target.value })} /></Field>
            <Field label="Limit"><input className="input" type="number" step="0.01" value={form.creditLimit} onChange={(e) => setForm({ ...form, creditLimit: Number(e.target.value) })} /></Field>
            <Field label="Outstanding"><input className="input" type="number" step="0.01" value={form.outstanding} onChange={(e) => setForm({ ...form, outstanding: Number(e.target.value) })} /></Field>
          </FormCard>
          <FormCard title="Repay" onSubmit={onRepay} saving={saving} submitLabel="Repay">
            <Field label="Card">
              <select className="input" value={repay.creditCardId} onChange={(e) => setRepay({ ...repay, creditCardId: e.target.value })} required>
                <option value="">Select</option>
                {rows.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
              </select>
            </Field>
            <Field label="Amount"><input className="input" type="number" step="0.01" value={repay.amount} onChange={(e) => setRepay({ ...repay, amount: Number(e.target.value) })} required /></Field>
            <Field label="From wallet">
              <select className="input" value={repay.walletId} onChange={(e) => setRepay({ ...repay, walletId: e.target.value })} required>
                <option value="">Select</option>
                {wallets.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
              </select>
            </Field>
          </FormCard>
        </div>
        <div className="space-y-3">
          {rows.map((c) => (
            <div key={c.id} className="panel p-5">
              <div className="flex justify-between">
                <div>
                  <div className="font-semibold">{c.name}</div>
                  <div className="text-xs text-[var(--muted)]">{c.bankName || "Card"} · {c.utilization ?? 0}%</div>
                </div>
                <div className="text-right">
                  <div className="font-bold">{money(c.outstandingMinor, c.currency)}</div>
                  <div className="text-xs text-[var(--muted)]">Avail {money(c.availableMinor ?? 0, c.currency)}</div>
                </div>
              </div>
            </div>
          ))}
          {rows.length === 0 ? <p className="panel p-5 text-sm text-[var(--muted)]">No cards yet.</p> : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
