"use client";

import { FormEvent, useEffect, useState } from "react";

type Org = { id: string; name: string };
type License = {
  id: string;
  key: string;
  status: string;
  deviceLabel: string | null;
  deviceId: string | null;
  expiresAt: string | null;
  lastSeenAt: string | null;
  organization: { id: string; name: string };
  user: { name: string; email: string } | null;
};

export default function LicensesPage() {
  const [licenses, setLicenses] = useState<License[]>([]);
  const [orgs, setOrgs] = useState<Org[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [createdKey, setCreatedKey] = useState<string | null>(null);
  const [form, setForm] = useState({
    organizationId: "",
    deviceLabel: "",
    daysValid: 30,
  });

  async function load() {
    setError(null);
    const [licRes, orgRes] = await Promise.all([
      fetch("/api/admin/licenses"),
      fetch("/api/admin/organizations"),
    ]);
    const licData = await licRes.json();
    const orgData = await orgRes.json();
    if (!licRes.ok) {
      setError(licData.error || "Failed to load licenses");
      return;
    }
    if (!orgRes.ok) {
      setError(orgData.error || "Failed to load clients");
      return;
    }
    setLicenses(licData);
    setOrgs(orgData);
    if (!form.organizationId && orgData[0]) {
      setForm((f) => ({ ...f, organizationId: orgData[0].id }));
    }
  }

  useEffect(() => {
    void load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  async function onCreate(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    setCreatedKey(null);
    try {
      const res = await fetch("/api/admin/licenses", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          organizationId: form.organizationId,
          deviceLabel: form.deviceLabel || undefined,
          daysValid: Number(form.daysValid),
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Create failed");
      setCreatedKey(data.key);
      setForm((f) => ({ ...f, deviceLabel: "" }));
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
        <h1 className="text-3xl font-extrabold tracking-tight">Licenses</h1>
        <p className="text-[var(--muted)] mt-1">
          Keys that unlock FinTrack on a client&apos;s device via the app API.
        </p>
      </div>

      <form onSubmit={onCreate} className="card p-5 grid gap-4 md:grid-cols-3">
        <div>
          <label className="block text-sm font-semibold mb-1">Client</label>
          <select
            className="input"
            value={form.organizationId}
            onChange={(e) =>
              setForm({ ...form, organizationId: e.target.value })
            }
            required
          >
            {orgs.map((o) => (
              <option key={o.id} value={o.id}>
                {o.name}
              </option>
            ))}
          </select>
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Device label</label>
          <input
            className="input"
            value={form.deviceLabel}
            onChange={(e) => setForm({ ...form, deviceLabel: e.target.value })}
            placeholder="Owner phone"
          />
        </div>
        <div>
          <label className="block text-sm font-semibold mb-1">Valid days</label>
          <input
            className="input"
            type="number"
            min={1}
            value={form.daysValid}
            onChange={(e) =>
              setForm({ ...form, daysValid: Number(e.target.value) })
            }
            required
          />
        </div>
        <div className="md:col-span-3">
          <button className="btn btn-primary" disabled={saving || !form.organizationId}>
            {saving ? "Issuing…" : "Issue license key"}
          </button>
        </div>
      </form>

      {createdKey && (
        <div className="card p-4">
          <p className="text-sm font-semibold text-[var(--muted)]">
            Copy this key into the mobile app
          </p>
          <p className="font-mono text-lg font-bold mt-1">{createdKey}</p>
        </div>
      )}

      {error && (
        <p className="text-sm font-semibold text-[var(--warn)]">{error}</p>
      )}

      <section className="card overflow-hidden">
        <div className="px-5 py-4 border-b border-[var(--line)] font-extrabold">
          Issued licenses ({licenses.length})
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="text-left text-[var(--muted)]">
              <tr>
                <th className="px-5 py-3 font-semibold">Key</th>
                <th className="px-5 py-3 font-semibold">Client</th>
                <th className="px-5 py-3 font-semibold">Device</th>
                <th className="px-5 py-3 font-semibold">Status</th>
                <th className="px-5 py-3 font-semibold">Expires</th>
                <th className="px-5 py-3 font-semibold">Last seen</th>
              </tr>
            </thead>
            <tbody>
              {licenses.map((lic) => (
                <tr key={lic.id} className="border-t border-[var(--line)]">
                  <td className="px-5 py-3 font-mono text-xs">{lic.key}</td>
                  <td className="px-5 py-3">{lic.organization.name}</td>
                  <td className="px-5 py-3">{lic.deviceLabel ?? "—"}</td>
                  <td className="px-5 py-3">{lic.status}</td>
                  <td className="px-5 py-3">
                    {lic.expiresAt
                      ? new Date(lic.expiresAt).toLocaleDateString()
                      : "—"}
                  </td>
                  <td className="px-5 py-3">
                    {lic.lastSeenAt
                      ? new Date(lic.lastSeenAt).toLocaleString()
                      : "Never"}
                  </td>
                </tr>
              ))}
              {licenses.length === 0 && (
                <tr>
                  <td colSpan={6} className="px-5 py-8 text-[var(--muted)]">
                    No licenses issued yet.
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
