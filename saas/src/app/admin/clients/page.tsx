"use client";

import { FormEvent, useEffect, useMemo, useState } from "react";
import Link from "next/link";

type Plan = {
  id: string;
  name: string;
  code: string;
  priceMonthly: number;
  currency: string;
  isTrial?: boolean;
  trialDays?: number;
};
type Org = {
  id: string;
  name: string;
  slug: string;
  contactEmail: string;
  status: string;
  subscriptions: {
    status: string;
    trialEndsAt?: string | null;
    plan: Plan;
  }[];
  _count: { users: number; licenses: number };
};

function badge(status: string) {
  if (status === "ACTIVE") return "badge badge-active";
  if (status === "TRIAL") return "badge badge-trial";
  return "badge badge-suspended";
}

export default function ClientsPage() {
  const [orgs, setOrgs] = useState<Org[]>([]);
  const [plans, setPlans] = useState<Plan[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [inviteResult, setInviteResult] = useState<{
    email: string;
    tempPassword: string;
    licenseKey: string;
    inviteEmailed: boolean;
    orgName: string;
  } | null>(null);
  const [form, setForm] = useState({
    name: "",
    contactEmail: "",
    contactPhone: "",
    planId: "",
    accessType: "trial" as "trial" | "paid",
    trialDays: 14,
  });

  async function load() {
    setLoading(true);
    setError(null);
    try {
      const [orgRes, planRes] = await Promise.all([
        fetch("/api/admin/organizations"),
        fetch("/api/admin/plans"),
      ]);
      const orgData = await orgRes.json();
      const planData = await planRes.json();
      if (!orgRes.ok) throw new Error(orgData.error || "Failed to load clients");
      if (!planRes.ok) throw new Error(planData.error || "Failed to load plans");
      setOrgs(orgData);
      setPlans(planData);
      const trialPlan = planData.find((p: Plan) => p.isTrial || p.code === "trial");
      const defaultPlan = trialPlan ?? planData[0];
      if (!form.planId && defaultPlan) {
        setForm((f) => ({
          ...f,
          planId: defaultPlan.id,
          accessType: defaultPlan.isTrial ? "trial" : f.accessType,
          trialDays: defaultPlan.trialDays || 14,
        }));
      }
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to load");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const selectedPlan = useMemo(
    () => plans.find((p) => p.id === form.planId),
    [plans, form.planId],
  );

  async function onCreate(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const status = form.accessType === "trial" ? "TRIAL" : "ACTIVE";
      const res = await fetch("/api/admin/organizations", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: form.name,
          contactEmail: form.contactEmail,
          contactPhone: form.contactPhone || undefined,
          planId: form.planId || undefined,
          status,
          trialDays:
            form.accessType === "trial" ? Number(form.trialDays) : undefined,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Create failed");
      if (data.owner?.tempPassword) {
        setInviteResult({
          email: data.owner.email,
          tempPassword: data.owner.tempPassword,
          licenseKey: data.licenseKey,
          inviteEmailed: Boolean(data.inviteEmailed),
          orgName: data.name,
        });
      }
      const trialPlan = plans.find((p) => p.isTrial || p.code === "trial");
      setForm({
        name: "",
        contactEmail: "",
        contactPhone: "",
        planId: trialPlan?.id ?? plans[0]?.id ?? "",
        accessType: "trial",
        trialDays: trialPlan?.trialDays || 14,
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
        <h1 className="display text-4xl tracking-tight">Clients</h1>
        <p className="text-[var(--muted)] mt-1">
          Onboard organizations on Trial or paid plans. We create a login user,
          email the invite with a temporary password, and issue a mobile license.
        </p>
      </div>

      {inviteResult && (
        <div className="card p-5 border border-[var(--brand)] bg-[rgba(15,159,134,0.06)] space-y-2">
          <p className="font-extrabold text-lg">Client invite ready</p>
          <p className="text-sm">
            {inviteResult.inviteEmailed
              ? `Email sent to ${inviteResult.email}`
              : `Email may not have sent — share these credentials with ${inviteResult.email}`}
          </p>
          <p className="text-sm">
            <strong>Org:</strong> {inviteResult.orgName}
          </p>
          <p className="text-sm font-mono">
            <strong>Password:</strong> {inviteResult.tempPassword}
          </p>
          <p className="text-sm font-mono">
            <strong>License:</strong> {inviteResult.licenseKey}
          </p>
          <p className="text-sm text-[var(--muted)]">
            Login: <code>/app/login</code> · they should change password under
            Account (or use Forgot password).
          </p>
          <button
            type="button"
            className="btn btn-secondary"
            onClick={() => setInviteResult(null)}
          >
            Dismiss
          </button>
        </div>
      )}

      <form onSubmit={onCreate} className="card p-5 grid gap-4 md:grid-cols-2">
        <div className="md:col-span-2">
          <label className="block text-sm font-semibold mb-2">Access type</label>
          <div className="inline-flex p-1 rounded-2xl bg-[var(--bg)] border border-[var(--line)]">
            <button
              type="button"
              className={`px-4 py-2 rounded-xl text-sm font-bold ${
                form.accessType === "trial"
                  ? "bg-[var(--accent)] text-[var(--ink)]"
                  : "text-[var(--muted)]"
              }`}
              onClick={() => {
                const trialPlan = plans.find((p) => p.isTrial || p.code === "trial");
                setForm({
                  ...form,
                  accessType: "trial",
                  planId: trialPlan?.id ?? form.planId,
                  trialDays: trialPlan?.trialDays || form.trialDays || 14,
                });
              }}
            >
              Trial version
            </button>
            <button
              type="button"
              className={`px-4 py-2 rounded-xl text-sm font-bold ${
                form.accessType === "paid"
                  ? "bg-[var(--brand)] text-white"
                  : "text-[var(--muted)]"
              }`}
              onClick={() => {
                const paid = plans.find((p) => !p.isTrial && p.code !== "trial");
                setForm({
                  ...form,
                  accessType: "paid",
                  planId: paid?.id ?? form.planId,
                });
              }}
            >
              Paid subscription
            </button>
          </div>
        </div>

        <div>
          <label className="block text-sm font-semibold mb-1">Client name</label>
          <input
            className="input"
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
            required
            placeholder="Acme Trading LLC"
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Contact email</label>
          <input
            className="input"
            type="email"
            value={form.contactEmail}
            onChange={(e) => setForm({ ...form, contactEmail: e.target.value })}
            required
            placeholder="owner@client.com"
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Phone</label>
          <input
            className="input"
            value={form.contactPhone}
            onChange={(e) => setForm({ ...form, contactPhone: e.target.value })}
            placeholder="+9715…"
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Plan</label>
          <select
            className="input"
            value={form.planId}
            onChange={(e) => {
              const plan = plans.find((p) => p.id === e.target.value);
              setForm({
                ...form,
                planId: e.target.value,
                accessType: plan?.isTrial ? "trial" : form.accessType,
                trialDays: plan?.trialDays || form.trialDays,
              });
            }}
          >
            {plans.map((p) => (
              <option key={p.id} value={p.id}>
                {p.name}
                {p.isTrial
                  ? ` — Free trial (${p.trialDays || 14} days)`
                  : ` — ${p.currency} ${p.priceMonthly}/mo`}
              </option>
            ))}
          </select>
        </div>

        {form.accessType === "trial" && (
          <div>
            <label className="block text-sm font-semibold mb-1">
              Trial length (days)
            </label>
            <select
              className="input"
              value={form.trialDays}
              onChange={(e) =>
                setForm({ ...form, trialDays: Number(e.target.value) })
              }
            >
              <option value={7}>7 days</option>
              <option value={14}>14 days</option>
              <option value={30}>30 days</option>
              <option value={60}>60 days</option>
            </select>
            <p className="text-xs text-[var(--muted)] mt-1">
              Client gets full access until the trial ends
              {selectedPlan?.isTrial ? " on the Trial plan" : ""}.
            </p>
          </div>
        )}

        <div className="flex items-end">
          <button className="btn btn-primary w-full" disabled={saving}>
            {saving
              ? "Creating…"
              : form.accessType === "trial"
                ? "Create trial client"
                : "Create paid client"}
          </button>
        </div>
      </form>

      {error && (
        <p className="text-sm font-semibold text-[var(--warn)]">{error}</p>
      )}

      <section className="card overflow-hidden">
        <div className="px-5 py-4 border-b border-[var(--line)] font-extrabold">
          All clients {loading ? "(loading…)" : `(${orgs.length})`}
        </div>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Client</th>
                <th>Status</th>
                <th>Plan</th>
                <th>Users</th>
                <th>Licenses</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {orgs.map((org) => {
                const sub = org.subscriptions[0];
                return (
                  <tr key={org.id}>
                    <td>
                      <div className="font-bold">{org.name}</div>
                      <div className="text-[var(--muted)]">{org.contactEmail}</div>
                    </td>
                    <td>
                      <span className={badge(org.status)}>{org.status}</span>
                      {org.status === "TRIAL" && sub?.trialEndsAt && (
                        <div className="text-xs text-[var(--muted)] mt-1">
                          ends {new Date(sub.trialEndsAt).toLocaleDateString()}
                        </div>
                      )}
                    </td>
                    <td>{sub?.plan.name ?? "—"}</td>
                    <td>{org._count.users}</td>
                    <td>{org._count.licenses}</td>
                    <td className="text-right">
                      <Link
                        href={`/admin/clients/${org.id}`}
                        className="text-[var(--brand)] font-semibold"
                      >
                        Manage
                      </Link>
                    </td>
                  </tr>
                );
              })}
              {!loading && orgs.length === 0 && (
                <tr>
                  <td colSpan={6} className="text-[var(--muted)]">
                    No clients yet.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
