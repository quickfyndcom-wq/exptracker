"use client";

import { FormEvent, useEffect, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = { id: string; name: string };
type Schedule = {
  id: string;
  employer: string;
  netMinor: number;
  currency: string;
  salaryDay: number;
  wallet?: Wallet | null;
};

export default function SalaryPage() {
  const [rows, setRows] = useState<Schedule[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    employer: "",
    net: 0,
    salaryDay: 1,
    walletId: "",
    currency: "AED",
  });

  async function load() {
    const [sRes, wRes] = await Promise.all([
      fetch("/api/client/salary-schedules"),
      fetch("/api/client/wallets"),
    ]);
    const sData = await sRes.json();
    const wData = await wRes.json();
    if (!sRes.ok) setError(sData.error || "Failed");
    else setRows(sData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/salary-schedules", {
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
    setForm({ employer: "", net: 0, salaryDay: 1, walletId: "", currency: "AED" });
    await load();
  }

  async function confirmReceived(schedule: Schedule) {
    setSaving(true);
    const res = await fetch("/api/client/income-records", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        salaryScheduleId: schedule.id,
        amount: schedule.netMinor / 100,
        currency: schedule.currency,
        confirm: true,
      }),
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
    <ModuleScaffold title="Salary" subtitle="Schedules & confirm received">
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add schedule" onSubmit={onSubmit} saving={saving}>
          <Field label="Employer">
            <input
              className="input"
              value={form.employer}
              onChange={(e) => setForm({ ...form, employer: e.target.value })}
              required
            />
          </Field>
          <Field label="Net amount">
            <input
              className="input"
              type="number"
              step="0.01"
              value={form.net}
              onChange={(e) => setForm({ ...form, net: Number(e.target.value) })}
              required
            />
          </Field>
          <Field label="Salary day">
            <input
              className="input"
              type="number"
              min={1}
              max={28}
              value={form.salaryDay}
              onChange={(e) => setForm({ ...form, salaryDay: Number(e.target.value) })}
            />
          </Field>
          <Field label="Receiving wallet">
            <select
              className="input"
              value={form.walletId}
              onChange={(e) => setForm({ ...form, walletId: e.target.value })}
            >
              <option value="">Select wallet</option>
              {wallets.map((w) => (
                <option key={w.id} value={w.id}>
                  {w.name}
                </option>
              ))}
            </select>
          </Field>
        </FormCard>

        <div className="panel p-5 space-y-3">
          <h2 className="font-bold text-lg">Schedules</h2>
          {rows.map((r) => (
            <div key={r.id} className="border-b border-[var(--line)] py-3 space-y-2">
              <div className="flex justify-between gap-3">
                <div>
                  <div className="font-semibold">{r.employer}</div>
                  <div className="text-xs text-[var(--muted)]">
                    Day {r.salaryDay}
                    {r.wallet ? ` · ${r.wallet.name}` : ""}
                  </div>
                </div>
                <div className="font-bold">{money(r.netMinor, r.currency)}</div>
              </div>
              <button
                type="button"
                className="btn btn-secondary text-sm"
                disabled={saving}
                onClick={() => void confirmReceived(r)}
              >
                Confirm received
              </button>
            </div>
          ))}
          {rows.length === 0 ? (
            <p className="text-sm text-[var(--muted)]">No salary schedules yet.</p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
