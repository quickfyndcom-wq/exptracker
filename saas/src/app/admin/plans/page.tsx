"use client";

import { FormEvent, useEffect, useState } from "react";

type Plan = {
  id: string;
  code: string;
  name: string;
  description: string | null;
  priceMonthly: number;
  priceYearly: number;
  currency: string;
  maxUsers: number;
  maxDevices: number;
  trialDays?: number;
  isTrial?: boolean;
  featuresJson: string;
  isActive: boolean;
};

export default function PlansPage() {
  const [plans, setPlans] = useState<Plan[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    code: "",
    name: "",
    description: "",
    priceMonthly: 49,
    priceYearly: 490,
    maxUsers: 5,
    maxDevices: 10,
    isTrial: false,
    trialDays: 14,
    features: "expense, income, wallets, reports",
  });

  async function load() {
    setError(null);
    const res = await fetch("/api/admin/plans");
    const data = await res.json();
    if (!res.ok) {
      setError(data.error || "Failed to load plans");
      return;
    }
    setPlans(data);
  }

  useEffect(() => {
    void load();
  }, []);

  async function onCreate(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const res = await fetch("/api/admin/plans", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          code: form.code,
          name: form.name,
          description: form.description || undefined,
          priceMonthly: Number(form.priceMonthly),
          priceYearly: Number(form.priceYearly),
          maxUsers: Number(form.maxUsers),
          maxDevices: Number(form.maxDevices),
          isTrial: form.isTrial,
          trialDays: Number(form.trialDays),
          features: form.features
            .split(",")
            .map((s) => s.trim())
            .filter(Boolean),
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Create failed");
      setForm({
        code: "",
        name: "",
        description: "",
        priceMonthly: 49,
        priceYearly: 490,
        maxUsers: 5,
        maxDevices: 10,
        isTrial: false,
        trialDays: 14,
        features: "expense, income, wallets, reports",
      });
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Create failed");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="space-y-8">
      <div>
        <h1 className="text-3xl font-extrabold tracking-tight">Plans</h1>
        <p className="text-[var(--muted)] mt-1">
          Subscription packages clients purchase for FinTrack access.
        </p>
      </div>

      <form onSubmit={onCreate} className="card p-5 grid gap-4 md:grid-cols-2">
        <div>
          <label className="block text-sm font-semibold mb-1">Code</label>
          <input
            className="input"
            value={form.code}
            onChange={(e) => setForm({ ...form, code: e.target.value })}
            required
            placeholder="pro"
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Name</label>
          <input
            className="input"
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
            required
            placeholder="Pro"
          />
        </div>
        <div className="md:col-span-2">
          <label className="block text-sm font-semibold mb-1">Description</label>
          <input
            className="input"
            value={form.description}
            onChange={(e) => setForm({ ...form, description: e.target.value })}
            placeholder="Best for growing teams"
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Monthly (AED)</label>
          <input
            className="input"
            type="number"
            min={0}
            value={form.priceMonthly}
            onChange={(e) =>
              setForm({ ...form, priceMonthly: Number(e.target.value) })
            }
            required
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Yearly (AED)</label>
          <input
            className="input"
            type="number"
            min={0}
            value={form.priceYearly}
            onChange={(e) =>
              setForm({ ...form, priceYearly: Number(e.target.value) })
            }
            required
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Max users</label>
          <input
            className="input"
            type="number"
            min={1}
            value={form.maxUsers}
            onChange={(e) =>
              setForm({ ...form, maxUsers: Number(e.target.value) })
            }
            required
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Max devices</label>
          <input
            className="input"
            type="number"
            min={1}
            value={form.maxDevices}
            onChange={(e) =>
              setForm({ ...form, maxDevices: Number(e.target.value) })
            }
            required
          />
        </div>
        <div className="md:col-span-2 flex flex-wrap items-center gap-4">
          <label className="flex items-center gap-2 text-sm font-semibold">
            <input
              type="checkbox"
              checked={form.isTrial}
              onChange={(e) =>
                setForm({
                  ...form,
                  isTrial: e.target.checked,
                  priceMonthly: e.target.checked ? 0 : form.priceMonthly,
                  priceYearly: e.target.checked ? 0 : form.priceYearly,
                })
              }
            />
            Trial version plan (free)
          </label>
          {form.isTrial && (
            <div className="flex items-center gap-2">
              <label className="text-sm font-semibold">Trial days</label>
              <input
                className="input w-24"
                type="number"
                min={1}
                value={form.trialDays}
                onChange={(e) =>
                  setForm({ ...form, trialDays: Number(e.target.value) })
                }
              />
            </div>
          )}
        </div>
        <div className="md:col-span-2">
          <label className="block text-sm font-semibold mb-1">
            Features (comma-separated)
          </label>
          <input
            className="input"
            value={form.features}
            onChange={(e) => setForm({ ...form, features: e.target.value })}
          />
        </div>
        <div className="md:col-span-2">
          <button className="btn btn-primary" disabled={saving}>
            {saving ? "Creating…" : "Create plan"}
          </button>
        </div>
      </form>

      {error && (
        <p className="text-sm font-semibold text-[var(--warn)]">{error}</p>
      )}

      <section className="grid gap-4 md:grid-cols-2">
        {plans.map((plan) => {
          let features: string[] = [];
          try {
            features = JSON.parse(plan.featuresJson || "[]");
          } catch {
            features = [];
          }
          return (
            <article key={plan.id} className="card p-5">
              <div className="flex items-start justify-between gap-3">
                <div>
                  <p className="text-xs font-bold uppercase tracking-wide text-[var(--brand)]">
                    {plan.code}
                  </p>
                  <h2 className="text-xl font-extrabold mt-1">{plan.name}</h2>
                </div>
                <div className="flex gap-2">
                  {plan.isTrial && <span className="badge badge-trial">Trial</span>}
                  <span
                    className={
                      plan.isActive ? "badge badge-active" : "badge badge-suspended"
                    }
                  >
                    {plan.isActive ? "Active" : "Off"}
                  </span>
                </div>
              </div>
              <p className="text-sm text-[var(--muted)] mt-2">
                {plan.description || "No description"}
              </p>
              <p className="mt-4 text-2xl font-extrabold">
                {plan.isTrial
                  ? "Free"
                  : `${plan.currency} ${plan.priceMonthly}`}
                {!plan.isTrial && (
                  <span className="text-sm font-semibold text-[var(--muted)]">
                    /mo
                  </span>
                )}
              </p>
              <p className="text-sm text-[var(--muted)]">
                {plan.isTrial
                  ? `${plan.trialDays || 14} day trial · ${plan.maxUsers} users · ${plan.maxDevices} devices`
                  : `or ${plan.currency} ${plan.priceYearly}/yr · ${plan.maxUsers} users · ${plan.maxDevices} devices`}
              </p>
              <ul className="mt-4 space-y-1 text-sm">
                {features.map((f) => (
                  <li key={f}>• {f}</li>
                ))}
              </ul>
            </article>
          );
        })}
      </section>
    </div>
  );
}
