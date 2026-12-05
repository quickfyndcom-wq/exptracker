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
  accruedInterestMinor: number;
  interestRatePercent: number;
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
    interestRatePercent: 0,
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
    setError(null);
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
    setForm({
      counterparty: "",
      direction: "borrowed",
      principal: 0,
      interestRatePercent: 0,
    });
    await load();
  }

  async function repay(debtId: string, amountMinor: number) {
    const amount = amountMinor / 100;
    setSaving(true);
    setError(null);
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

  async function accrue(debtId: string) {
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/personal-debts/accrue", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ debtId }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    await load();
  }

  async function removeDebt(id: string) {
    if (!confirm("Delete this debt?")) return;
    setSaving(true);
    setError(null);
    const res = await fetch(`/api/client/personal-debts?id=${id}`, {
      method: "DELETE",
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    await load();
  }

  const previewInterest =
    form.principal > 0 && form.interestRatePercent > 0
      ? (form.principal * form.interestRatePercent) / 100
      : 0;

  return (
    <ModuleScaffold
      title="Borrowed & lent"
      subtitle="Interest is % per month on remaining principal. Pay interest first, then principal."
    >
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add debt" onSubmit={onSubmit} saving={saving}>
          <Field label="Person">
            <input
              className="input"
              value={form.counterparty}
              onChange={(e) =>
                setForm({ ...form, counterparty: e.target.value })
              }
              required
            />
          </Field>
          <Field label="Direction">
            <select
              className="input"
              value={form.direction}
              onChange={(e) => setForm({ ...form, direction: e.target.value })}
            >
              <option value="borrowed">I borrowed</option>
              <option value="lent">I lent</option>
            </select>
          </Field>
          <Field label="Principal">
            <input
              className="input"
              type="number"
              step="0.01"
              value={form.principal || ""}
              onChange={(e) =>
                setForm({ ...form, principal: Number(e.target.value) })
              }
              required
            />
          </Field>
          <Field label="Interest % / month (on remaining principal)">
            <input
              className="input"
              type="number"
              step="0.01"
              min="0"
              value={form.interestRatePercent || ""}
              onChange={(e) =>
                setForm({
                  ...form,
                  interestRatePercent: Number(e.target.value),
                })
              }
              placeholder="e.g. 10"
            />
          </Field>
          {previewInterest > 0 ? (
            <p className="text-sm text-[var(--muted)]">
              Month 1 interest ≈ {previewInterest.toFixed(2)}. After you repay
              principal, next month’s % is only on the new balance.
            </p>
          ) : null}
        </FormCard>
        <div className="space-y-3">
          {rows.map((d) => {
            const total = d.outstandingMinor + (d.accruedInterestMinor || 0);
            const next =
              d.outstandingMinor > 0 && d.interestRatePercent > 0
                ? Math.round(
                    (d.outstandingMinor * d.interestRatePercent) / 100,
                  )
                : 0;
            return (
              <div key={d.id} className="panel p-5 space-y-2">
                <div className="flex justify-between gap-3">
                  <div>
                    <div className="font-semibold">{d.counterparty}</div>
                    <div className="text-xs uppercase tracking-wider text-[var(--muted)]">
                      {d.direction} · {d.status}
                      {d.interestRatePercent
                        ? ` · ${d.interestRatePercent}%/mo`
                        : ""}
                    </div>
                  </div>
                  <div className="text-right">
                    <div className="font-bold">
                      {money(total, d.currency)}
                    </div>
                    <button
                      type="button"
                      className="text-xs font-bold text-[var(--warn)] mt-1"
                      disabled={saving}
                      onClick={() => void removeDebt(d.id)}
                    >
                      Delete
                    </button>
                  </div>
                </div>
                <p className="text-sm text-[var(--muted)]">
                  Principal {money(d.outstandingMinor, d.currency)} · Interest
                  due {money(d.accruedInterestMinor || 0, d.currency)}
                  {next > 0
                    ? ` · Next month if charged ${money(next, d.currency)}`
                    : ""}
                </p>
                {d.status === "open" ? (
                  <div className="flex flex-wrap gap-2">
                    {d.interestRatePercent > 0 ? (
                      <button
                        type="button"
                        className="btn btn-ghost text-sm"
                        disabled={saving}
                        onClick={() => void accrue(d.id)}
                      >
                        Add month interest
                      </button>
                    ) : null}
                    <button
                      type="button"
                      className="btn btn-secondary text-sm"
                      disabled={saving}
                      onClick={() => void repay(d.id, total)}
                    >
                      Pay / collect all due
                    </button>
                  </div>
                ) : null}
              </div>
            );
          })}
          {rows.length === 0 ? (
            <p className="panel p-5 text-sm text-[var(--muted)]">
              No personal debts yet. Example: 10,000 @ 10%/mo → 1,000 interest.
              Pay interest + any principal; next % is on the remaining balance.
            </p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
