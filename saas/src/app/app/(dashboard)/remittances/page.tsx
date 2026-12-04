"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = { id: string; name: string };
type Recipient = { id: string; name: string; receiveCurrency: string };
type Remittance = {
  id: string;
  sendMinor: number;
  sendCurrency: string;
  receiveMinor: number;
  receiveCurrency: string;
  feeMinor: number;
  recipient?: Recipient | null;
  occurredAt: string;
};

export default function RemittancesPage() {
  const [rows, setRows] = useState<Remittance[]>([]);
  const [recipients, setRecipients] = useState<Recipient[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [recipientForm, setRecipientForm] = useState({ name: "", receiveCurrency: "INR" });
  const [form, setForm] = useState({
    recipientId: "",
    walletId: "",
    send: 0,
    receive: 0,
    fee: 0,
    rate: "",
    provider: "",
  });

  async function load() {
    const [rRes, pRes, wRes] = await Promise.all([
      fetch("/api/client/remittances"),
      fetch("/api/client/remittance-recipients"),
      fetch("/api/client/wallets"),
    ]);
    const rData = await rRes.json();
    const pData = await pRes.json();
    const wData = await wRes.json();
    if (!rRes.ok) setError(rData.error || "Failed");
    else setRows(rData);
    if (pRes.ok) setRecipients(pData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  async function addRecipient(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/remittance-recipients", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(recipientForm),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setRecipientForm({ name: "", receiveCurrency: "INR" });
    await load();
  }

  async function addRemit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/remittances", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        ...form,
        recipientId: form.recipientId || undefined,
        walletId: form.walletId || undefined,
      }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setForm({ recipientId: "", walletId: "", send: 0, receive: 0, fee: 0, rate: "", provider: "" });
    await load();
  }

  return (
    <ModuleScaffold title="Remittances" subtitle="Family support · UAE → India style">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <div className="space-y-5">
          <FormCard title="Add recipient" onSubmit={addRecipient} saving={saving}>
            <Field label="Name"><input className="input" value={recipientForm.name} onChange={(e) => setRecipientForm({ ...recipientForm, name: e.target.value })} required /></Field>
            <Field label="Receive currency"><input className="input" value={recipientForm.receiveCurrency} onChange={(e) => setRecipientForm({ ...recipientForm, receiveCurrency: e.target.value })} /></Field>
          </FormCard>
          <FormCard title="Record transfer" onSubmit={addRemit} saving={saving} submitLabel="Record">
            <Field label="Recipient">
              <select className="input" value={form.recipientId} onChange={(e) => setForm({ ...form, recipientId: e.target.value })}>
                <option value="">Select</option>
                {recipients.map((r) => <option key={r.id} value={r.id}>{r.name}</option>)}
              </select>
            </Field>
            <Field label="From wallet">
              <select className="input" value={form.walletId} onChange={(e) => setForm({ ...form, walletId: e.target.value })}>
                <option value="">Select</option>
                {wallets.map((w) => <option key={w.id} value={w.id}>{w.name}</option>)}
              </select>
            </Field>
            <Field label="Send (AED)"><input className="input" type="number" step="0.01" value={form.send} onChange={(e) => setForm({ ...form, send: Number(e.target.value) })} required /></Field>
            <Field label="Receive (INR)"><input className="input" type="number" step="0.01" value={form.receive} onChange={(e) => setForm({ ...form, receive: Number(e.target.value) })} /></Field>
            <Field label="Fee"><input className="input" type="number" step="0.01" value={form.fee} onChange={(e) => setForm({ ...form, fee: Number(e.target.value) })} /></Field>
            <Field label="Rate"><input className="input" value={form.rate} onChange={(e) => setForm({ ...form, rate: e.target.value })} placeholder="22.70" /></Field>
          </FormCard>
        </div>
        <div className="space-y-3">
          {rows.map((r) => (
            <div key={r.id} className="panel p-5 flex justify-between gap-3">
              <div>
                <div className="font-semibold">{r.recipient?.name || "Remittance"}</div>
                <div className="text-xs text-[var(--muted)]">{new Date(r.occurredAt).toLocaleDateString()}</div>
              </div>
              <div className="text-right">
                <div className="font-bold">{money(r.sendMinor, r.sendCurrency)}</div>
                <div className="text-xs text-[var(--muted)]">
                  {money(r.receiveMinor, r.receiveCurrency)} · fee {money(r.feeMinor, r.sendCurrency)}
                </div>
              </div>
            </div>
          ))}
          {rows.length === 0 ? <p className="panel p-5 text-sm text-[var(--muted)]">No remittances yet.</p> : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
