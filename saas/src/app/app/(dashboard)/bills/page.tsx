"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = { id: string; name: string };
type Occurrence = {
  id: string;
  dueDate: string;
  status: string;
  amountMinor: number;
  currency: string;
};
type Bill = {
  id: string;
  name: string;
  amountMinor: number;
  currency: string;
  dueDay: number;
  occurrences?: Occurrence[];
};

export default function BillsPage() {
  const [rows, setRows] = useState<Bill[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: "",
    amount: 0,
    dueDay: 1,
    walletId: "",
  });

  async function load() {
    const [bRes, wRes] = await Promise.all([
      fetch("/api/client/bills"),
      fetch("/api/client/wallets"),
    ]);
    const bData = await bRes.json();
    const wData = await wRes.json();
    if (!bRes.ok) setError(bData.error || "Failed");
    else setRows(bData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/bills", {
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
    setForm({ name: "", amount: 0, dueDay: 1, walletId: "" });
    await load();
  }

  async function pay(occurrenceId: string, walletId?: string) {
    setSaving(true);
    const res = await fetch("/api/client/bills/pay", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ occurrenceId, walletId }),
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
    <ModuleScaffold title="Bills" subtitle="Recurring payments & due occurrences">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add bill" onSubmit={onSubmit} saving={saving}>
          <Field label="Name"><input className="input" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} required /></Field>
          <Field label="Amount"><input className="input" type="number" step="0.01" value={form.amount} onChange={(e) => setForm({ ...form, amount: Number(e.target.value) })} required /></Field>
          <Field label="Due day"><input className="input" type="number" min={1} max={28} value={form.dueDay} onChange={(e) => setForm({ ...form, dueDay: Number(e.target.value) })} /></Field>
          <Field label="Wallet">
            <select className="input" value={form.walletId} onChange={(e) => setForm({ ...form, walletId: e.target.value })}>
              <option value="">Optional</option>
              {wallets.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
            </select>
          </Field>
        </FormCard>
        <div className="space-y-3">
          {rows.map((b) => (
            <div key={b.id} className="panel p-5 space-y-2">
              <div className="flex justify-between">
                <div>
                  <div className="font-semibold">{b.name}</div>
                  <div className="text-xs text-[var(--muted)]">Due day {b.dueDay}</div>
                </div>
                <div className="font-bold">{money(b.amountMinor, b.currency)}</div>
              </div>
              {(b.occurrences || []).map((o) => (
                <div key={o.id} className="flex items-center justify-between text-sm gap-2">
                  <span className="text-[var(--muted)]">
                    {new Date(o.dueDate).toLocaleDateString()} · {o.status}
                  </span>
                  {o.status !== "paid" ? (
                    <button type="button" className="btn btn-secondary text-xs" disabled={saving} onClick={() => void pay(o.id, form.walletId || undefined)}>
                      Pay
                    </button>
                  ) : null}
                </div>
              ))}
            </div>
          ))}
          {rows.length === 0 ? <p className="panel p-5 text-sm text-[var(--muted)]">No bills yet.</p> : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
