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
  alertEmail: boolean;
  alertApp: boolean;
  alertUpcoming: boolean;
  alertOverdue: boolean;
  alertDaysBefore: number;
  occurrences?: Occurrence[];
};

const defaultForm = {
  name: "",
  amount: 0,
  dueDay: 1,
  walletId: "",
  alertEmail: true,
  alertApp: true,
  alertUpcoming: true,
  alertOverdue: true,
  alertDaysBefore: 3,
};

export default function BillsPage() {
  const [rows, setRows] = useState<Bill[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [ok, setOk] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState(defaultForm);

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
    setError(null);
    setOk(null);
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
    setForm(defaultForm);
    setOk("Upcoming due created — alerts enabled for app & email.");
    await load();
  }

  async function pay(occurrenceId: string, walletId?: string) {
    setSaving(true);
    setError(null);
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

  async function patchAlerts(
    id: string,
    patch: Partial<
      Pick<
        Bill,
        | "alertEmail"
        | "alertApp"
        | "alertUpcoming"
        | "alertOverdue"
        | "alertDaysBefore"
      >
    >,
  ) {
    setSaving(true);
    setError(null);
    const res = await fetch("/api/client/bills", {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ id, ...patch }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setRows((prev) => prev.map((b) => (b.id === id ? { ...b, ...data } : b)));
  }

  async function runAlerts() {
    setSaving(true);
    setError(null);
    setOk(null);
    const res = await fetch("/api/client/due-alerts/run", { method: "POST" });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed to send alerts");
      return;
    }
    setOk(
      `Alerts refreshed — ${data.apped ?? 0} app, ${data.emailed ?? 0} email, ${data.overdueFlipped ?? 0} marked overdue.`,
    );
    await load();
  }

  return (
    <ModuleScaffold
      title="Bills & dues"
      subtitle="Create upcoming dues and get app + email alerts before they’re due — and when they’re overdue."
    >
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      {ok ? <p className="text-sm font-semibold text-[var(--brand-deep)]">{ok}</p> : null}

      <div className="flex flex-wrap items-center gap-3">
        <button
          type="button"
          className="btn btn-secondary"
          disabled={saving}
          onClick={() => void runAlerts()}
        >
          Send due alerts now
        </button>
        <p className="text-xs text-[var(--muted)]">
          Runs upcoming + overdue checks for your bills and loan EMIs (email & in-app).
        </p>
      </div>

      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="Add upcoming due" onSubmit={onSubmit} saving={saving}>
          <Field label="Name">
            <input
              className="input"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              placeholder="Rent, DEWA, internet…"
              required
            />
          </Field>
          <Field label="Amount">
            <input
              className="input"
              type="number"
              step="0.01"
              value={form.amount}
              onChange={(e) => setForm({ ...form, amount: Number(e.target.value) })}
              required
            />
          </Field>
          <Field label="Due day of month">
            <input
              className="input"
              type="number"
              min={1}
              max={28}
              value={form.dueDay}
              onChange={(e) => setForm({ ...form, dueDay: Number(e.target.value) })}
            />
          </Field>
          <Field label="Wallet (optional)">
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

          <div className="rounded-xl border border-[var(--line)] bg-[#f7faf9] p-3 space-y-2">
            <p className="text-sm font-semibold">Alerts</p>
            <label className="flex items-center gap-2 text-sm">
              <input
                type="checkbox"
                checked={form.alertUpcoming}
                onChange={(e) =>
                  setForm({ ...form, alertUpcoming: e.target.checked })
                }
              />
              Upcoming due reminder
            </label>
            <label className="flex items-center gap-2 text-sm">
              <input
                type="checkbox"
                checked={form.alertOverdue}
                onChange={(e) =>
                  setForm({ ...form, alertOverdue: e.target.checked })
                }
              />
              Overdue alert
            </label>
            <label className="flex items-center gap-2 text-sm">
              <input
                type="checkbox"
                checked={form.alertEmail}
                onChange={(e) =>
                  setForm({ ...form, alertEmail: e.target.checked })
                }
              />
              Email
            </label>
            <label className="flex items-center gap-2 text-sm">
              <input
                type="checkbox"
                checked={form.alertApp}
                onChange={(e) => setForm({ ...form, alertApp: e.target.checked })}
              />
              In-app / mobile
            </label>
            <Field label="Remind me (days before)">
              <select
                className="input"
                value={form.alertDaysBefore}
                onChange={(e) =>
                  setForm({ ...form, alertDaysBefore: Number(e.target.value) })
                }
              >
                <option value={0}>On due day only</option>
                <option value={1}>1 day before</option>
                <option value={3}>3 days before</option>
                <option value={7}>7 days before</option>
                <option value={14}>14 days before</option>
              </select>
            </Field>
          </div>
        </FormCard>

        <div className="space-y-3">
          {rows.map((b) => (
            <div key={b.id} className="panel p-5 space-y-3">
              <div className="flex justify-between gap-3">
                <div>
                  <div className="font-semibold">{b.name}</div>
                  <div className="text-xs text-[var(--muted)]">
                    Due day {b.dueDay}
                    {b.alertUpcoming || b.alertOverdue
                      ? ` · alerts ${[
                          b.alertUpcoming ? `upcoming ${b.alertDaysBefore}d` : null,
                          b.alertOverdue ? "overdue" : null,
                          b.alertEmail ? "email" : null,
                          b.alertApp ? "app" : null,
                        ]
                          .filter(Boolean)
                          .join(" · ")}`
                      : " · alerts off"}
                  </div>
                </div>
                <div className="font-bold">{money(b.amountMinor, b.currency)}</div>
              </div>

              <div className="flex flex-wrap gap-3 text-xs">
                <label className="flex items-center gap-1.5">
                  <input
                    type="checkbox"
                    checked={b.alertUpcoming}
                    disabled={saving}
                    onChange={(e) =>
                      void patchAlerts(b.id, { alertUpcoming: e.target.checked })
                    }
                  />
                  Upcoming
                </label>
                <label className="flex items-center gap-1.5">
                  <input
                    type="checkbox"
                    checked={b.alertOverdue}
                    disabled={saving}
                    onChange={(e) =>
                      void patchAlerts(b.id, { alertOverdue: e.target.checked })
                    }
                  />
                  Overdue
                </label>
                <label className="flex items-center gap-1.5">
                  <input
                    type="checkbox"
                    checked={b.alertEmail}
                    disabled={saving}
                    onChange={(e) =>
                      void patchAlerts(b.id, { alertEmail: e.target.checked })
                    }
                  />
                  Email
                </label>
                <label className="flex items-center gap-1.5">
                  <input
                    type="checkbox"
                    checked={b.alertApp}
                    disabled={saving}
                    onChange={(e) =>
                      void patchAlerts(b.id, { alertApp: e.target.checked })
                    }
                  />
                  App
                </label>
                <select
                  className="input !py-1 !text-xs w-auto"
                  value={b.alertDaysBefore}
                  disabled={saving}
                  onChange={(e) =>
                    void patchAlerts(b.id, {
                      alertDaysBefore: Number(e.target.value),
                    })
                  }
                >
                  <option value={0}>Due day</option>
                  <option value={1}>1 day</option>
                  <option value={3}>3 days</option>
                  <option value={7}>7 days</option>
                  <option value={14}>14 days</option>
                </select>
              </div>

              {(b.occurrences || []).map((o) => (
                <div
                  key={o.id}
                  className="flex items-center justify-between text-sm gap-2"
                >
                  <span className="text-[var(--muted)]">
                    {new Date(o.dueDate).toLocaleDateString()} ·{" "}
                    <span
                      className={
                        o.status === "overdue"
                          ? "text-[var(--warn)] font-semibold"
                          : ""
                      }
                    >
                      {o.status}
                    </span>
                  </span>
                  {o.status !== "paid" ? (
                    <button
                      type="button"
                      className="btn btn-secondary text-xs"
                      disabled={saving}
                      onClick={() =>
                        void pay(o.id, form.walletId || undefined)
                      }
                    >
                      Pay
                    </button>
                  ) : null}
                </div>
              ))}
            </div>
          ))}
          {rows.length === 0 ? (
            <p className="panel p-5 text-sm text-[var(--muted)]">
              No upcoming dues yet — add rent, utilities, or any recurring bill.
            </p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
