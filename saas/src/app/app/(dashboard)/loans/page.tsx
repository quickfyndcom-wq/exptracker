"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = { id: string; name: string };
type Loan = {
  id: string;
  name: string;
  lender: string | null;
  principalMinor: number;
  outstandingMinor: number;
  emiMinor: number;
  currency: string;
  tenureMonths: number;
  installments?: { id: string; sequence: number; status: string; totalMinor: number }[];
};

export default function LoansPage() {
  const [rows, setRows] = useState<Loan[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: "",
    lender: "",
    principal: 0,
    emi: 0,
    tenureMonths: 12,
    interestRatePercent: 0,
    walletId: "",
  });

  async function load() {
    const [lRes, wRes] = await Promise.all([
      fetch("/api/client/loans"),
      fetch("/api/client/wallets"),
    ]);
    const lData = await lRes.json();
    const wData = await wRes.json();
    if (!lRes.ok) setError(lData.error || "Failed");
    else setRows(lData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/loans", {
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
    setForm({
      name: "",
      lender: "",
      principal: 0,
      emi: 0,
      tenureMonths: 12,
      interestRatePercent: 0,
      walletId: "",
    });
    await load();
  }

  async function pay(loanId: string) {
    setSaving(true);
    const res = await fetch("/api/client/loans/pay", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ loanId }),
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
    <ModuleScaffold title="Loans" subtitle="EMI schedules & payments">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add loan" onSubmit={onSubmit} saving={saving}>
          <Field label="Name">
            <input className="input" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} required />
          </Field>
          <Field label="Lender">
            <input className="input" value={form.lender} onChange={(e) => setForm({ ...form, lender: e.target.value })} />
          </Field>
          <Field label="Principal">
            <input className="input" type="number" step="0.01" value={form.principal} onChange={(e) => setForm({ ...form, principal: Number(e.target.value) })} required />
          </Field>
          <Field label="EMI">
            <input className="input" type="number" step="0.01" value={form.emi} onChange={(e) => setForm({ ...form, emi: Number(e.target.value) })} />
          </Field>
          <Field label="Tenure (months)">
            <input className="input" type="number" value={form.tenureMonths} onChange={(e) => setForm({ ...form, tenureMonths: Number(e.target.value) })} />
          </Field>
          <Field label="Pay-from wallet">
            <select className="input" value={form.walletId} onChange={(e) => setForm({ ...form, walletId: e.target.value })}>
              <option value="">Optional</option>
              {wallets.map((w) => (
                <option key={w.id} value={w.id}>{w.name}</option>
              ))}
            </select>
          </Field>
        </FormCard>

        <div className="space-y-3">
          {rows.map((l) => (
            <div key={l.id} className="panel p-5 space-y-2">
              <div className="flex justify-between">
                <div>
                  <div className="font-semibold">{l.name}</div>
                  <div className="text-xs text-[var(--muted)]">{l.lender || "Loan"} · {l.tenureMonths} mo</div>
                </div>
                <div className="text-right">
                  <div className="font-bold">{money(l.outstandingMinor, l.currency)}</div>
                  <div className="text-xs text-[var(--muted)]">EMI {money(l.emiMinor, l.currency)}</div>
                </div>
              </div>
              <button type="button" className="btn btn-secondary text-sm" disabled={saving || l.outstandingMinor <= 0} onClick={() => void pay(l.id)}>
                Pay next EMI
              </button>
            </div>
          ))}
          {rows.length === 0 ? <p className="panel p-5 text-sm text-[var(--muted)]">No loans yet.</p> : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
