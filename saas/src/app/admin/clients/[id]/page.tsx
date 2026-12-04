"use client";

import { FormEvent, useEffect, useState } from "react";
import Link from "next/link";
import { useParams } from "next/navigation";

type Detail = {
  id: string;
  name: string;
  slug: string;
  contactEmail: string;
  contactPhone: string | null;
  country: string;
  status: string;
  notes: string | null;
  users: {
    id: string;
    name: string;
    email: string;
    role: string;
    isActive: boolean;
    invitedAt?: string | null;
    lastLoginAt?: string | null;
  }[];
  licenses: {
    id: string;
    key: string;
    status: string;
    deviceLabel: string | null;
    expiresAt: string | null;
  }[];
  subscriptions: {
    id: string;
    status: string;
    billingCycle: string;
    endsAt: string | null;
    plan: { name: string; priceMonthly: number; currency: string };
  }[];
};

export default function ClientDetailPage() {
  const params = useParams<{ id: string }>();
  const [org, setOrg] = useState<Detail | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [status, setStatus] = useState("ACTIVE");
  const [notes, setNotes] = useState("");
  const [saving, setSaving] = useState(false);
  const [issuing, setIssuing] = useState(false);
  const [inviting, setInviting] = useState(false);
  const [newKey, setNewKey] = useState<string | null>(null);
  const [inviteResult, setInviteResult] = useState<{
    email: string;
    tempPassword: string;
  } | null>(null);
  const [inviteForm, setInviteForm] = useState({
    name: "",
    email: "",
    role: "CLIENT_ADMIN",
  });

  async function load() {
    setError(null);
    const res = await fetch(`/api/admin/organizations/${params.id}`);
    const data = await res.json();
    if (!res.ok) {
      setError(data.error || "Failed to load");
      return;
    }
    setOrg(data);
    setStatus(data.status);
    setNotes(data.notes ?? "");
  }

  useEffect(() => {
    void load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [params.id]);

  async function onSave(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const res = await fetch(`/api/admin/organizations/${params.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ status, notes }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Update failed");
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Update failed");
    } finally {
      setSaving(false);
    }
  }

  async function issueLicense() {
    setIssuing(true);
    setError(null);
    setNewKey(null);
    try {
      const res = await fetch("/api/admin/licenses", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          organizationId: params.id,
          daysValid: 30,
          deviceLabel: "Client device",
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "License create failed");
      setNewKey(data.key);
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "License create failed");
    } finally {
      setIssuing(false);
    }
  }

  async function inviteUser(e: FormEvent) {
    e.preventDefault();
    setInviting(true);
    setError(null);
    setInviteResult(null);
    try {
      const res = await fetch(`/api/admin/organizations/${params.id}/users`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(inviteForm),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Invite failed");
      setInviteResult({ email: data.email, tempPassword: data.tempPassword });
      setInviteForm({ name: "", email: "", role: "CLIENT_ADMIN" });
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Invite failed");
    } finally {
      setInviting(false);
    }
  }

  if (!org && !error) {
    return <p className="text-[var(--muted)]">Loading client…</p>;
  }

  if (!org) {
    return (
      <div>
        <p className="text-[var(--warn)] font-semibold">{error}</p>
        <Link href="/admin/clients" className="text-[var(--brand)] font-semibold">
          Back to clients
        </Link>
      </div>
    );
  }

  return (
    <div className="space-y-8">
      <div>
        <Link
          href="/admin/clients"
          className="text-sm font-semibold text-[var(--brand)]"
        >
          ← Clients
        </Link>
        <h1 className="display text-4xl tracking-tight mt-2">{org.name}</h1>
        <p className="text-[var(--muted)]">
          {org.contactEmail} · {org.slug}
        </p>
      </div>

      {error && <p className="text-sm font-semibold text-[var(--warn)]">{error}</p>}
      {newKey && (
        <div className="card p-4">
          <p className="text-sm font-semibold text-[var(--muted)]">New license key</p>
          <p className="font-mono text-lg font-bold mt-1">{newKey}</p>
        </div>
      )}
      {inviteResult && (
        <div className="card p-5 border-[var(--brand)]">
          <p className="text-sm font-extrabold uppercase tracking-[0.12em] text-[var(--brand-deep)]">
            Dashboard invite ready
          </p>
          <p className="mt-2 text-sm text-[var(--muted)]">
            Share these credentials so the user can open their client dashboard.
          </p>
          <div className="mt-3 grid gap-2 text-sm">
            <p>
              <span className="text-[var(--muted)]">Login:</span>{" "}
              <strong>/app/login</strong>
            </p>
            <p>
              <span className="text-[var(--muted)]">Email:</span>{" "}
              <strong>{inviteResult.email}</strong>
            </p>
            <p>
              <span className="text-[var(--muted)]">Temp password:</span>{" "}
              <strong className="font-mono">{inviteResult.tempPassword}</strong>
            </p>
          </div>
        </div>
      )}

      <div className="grid gap-6 lg:grid-cols-2">
        <form onSubmit={onSave} className="card p-5 space-y-4">
          <h2 className="display text-2xl">Access control</h2>
          <div>
            <label className="block text-sm font-semibold mb-1">Status</label>
            <select
              className="input"
              value={status}
              onChange={(e) => setStatus(e.target.value)}
            >
              <option value="TRIAL">Trial</option>
              <option value="ACTIVE">Active</option>
              <option value="SUSPENDED">Suspended</option>
              <option value="CANCELLED">Cancelled</option>
            </select>
          </div>
          <div>
            <label className="block text-sm font-semibold mb-1">Notes</label>
            <textarea
              className="input min-h-[100px]"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
            />
          </div>
          <button className="btn btn-primary" disabled={saving}>
            {saving ? "Saving…" : "Save changes"}
          </button>
        </form>

        <div className="card p-5 space-y-4">
          <div className="flex items-center justify-between gap-3">
            <h2 className="display text-2xl">Subscription</h2>
            <button
              className="btn btn-primary"
              onClick={issueLicense}
              disabled={issuing}
            >
              {issuing ? "Issuing…" : "Issue license"}
            </button>
          </div>
          {org.subscriptions[0] ? (
            <div className="space-y-2 text-sm">
              <p>
                <span className="text-[var(--muted)]">Plan:</span>{" "}
                <strong>{org.subscriptions[0].plan.name}</strong>
              </p>
              <p>
                <span className="text-[var(--muted)]">Status:</span>{" "}
                {org.subscriptions[0].status}
              </p>
              <p>
                <span className="text-[var(--muted)]">Billing:</span>{" "}
                {org.subscriptions[0].billingCycle} ·{" "}
                {org.subscriptions[0].plan.currency}{" "}
                {org.subscriptions[0].plan.priceMonthly}/mo
              </p>
            </div>
          ) : (
            <p className="text-sm text-[var(--muted)]">No subscription attached.</p>
          )}
        </div>
      </div>

      <section className="card p-5 space-y-4">
        <div>
          <h2 className="display text-2xl">Invite dashboard user</h2>
          <p className="text-sm text-[var(--muted)] mt-1">
            Creates a login for this client&apos;s separate expense dashboard.
          </p>
        </div>
        <form onSubmit={inviteUser} className="grid gap-4 md:grid-cols-4">
          <div>
            <label className="block text-sm font-semibold mb-1">Name</label>
            <input
              className="input"
              value={inviteForm.name}
              onChange={(e) =>
                setInviteForm({ ...inviteForm, name: e.target.value })
              }
              required
              placeholder="Aisha Owner"
            />
          </div>
          <div>
            <label className="block text-sm font-semibold mb-1">Email</label>
            <input
              className="input"
              type="email"
              value={inviteForm.email}
              onChange={(e) =>
                setInviteForm({ ...inviteForm, email: e.target.value })
              }
              required
              placeholder="owner@client.com"
            />
          </div>
          <div>
            <label className="block text-sm font-semibold mb-1">Role</label>
            <select
              className="input"
              value={inviteForm.role}
              onChange={(e) =>
                setInviteForm({ ...inviteForm, role: e.target.value })
              }
            >
              <option value="CLIENT_ADMIN">Client admin</option>
              <option value="END_USER">End user</option>
            </select>
          </div>
          <div className="flex items-end">
            <button className="btn btn-primary w-full" disabled={inviting}>
              {inviting ? "Creating…" : "Create account"}
            </button>
          </div>
        </form>
      </section>

      <section className="card overflow-hidden">
        <div className="px-5 py-4 border-b border-[var(--line)] font-extrabold">
          Dashboard users ({org.users.length})
        </div>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Name</th>
                <th>Email</th>
                <th>Role</th>
                <th>Active</th>
              </tr>
            </thead>
            <tbody>
              {org.users.map((u) => (
                <tr key={u.id}>
                  <td className="font-bold">{u.name}</td>
                  <td>{u.email}</td>
                  <td>{u.role}</td>
                  <td>{u.isActive ? "Yes" : "No"}</td>
                </tr>
              ))}
              {org.users.length === 0 && (
                <tr>
                  <td colSpan={4} className="text-[var(--muted)]">
                    No dashboard users yet — invite one above.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>

      <section className="card overflow-hidden">
        <div className="px-5 py-4 border-b border-[var(--line)] font-extrabold">
          Licenses ({org.licenses.length})
        </div>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Key</th>
                <th>Device</th>
                <th>Status</th>
                <th>Expires</th>
              </tr>
            </thead>
            <tbody>
              {org.licenses.map((lic) => (
                <tr key={lic.id}>
                  <td className="font-mono text-xs">{lic.key}</td>
                  <td>{lic.deviceLabel ?? "—"}</td>
                  <td>{lic.status}</td>
                  <td>
                    {lic.expiresAt
                      ? new Date(lic.expiresAt).toLocaleDateString()
                      : "—"}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
