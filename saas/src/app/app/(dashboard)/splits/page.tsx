"use client";

import { FormEvent, useEffect, useMemo, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Member = {
  id: string;
  displayName: string;
  email: string | null;
  shareMinor: number;
  paidMinor: number;
  role: string;
  status: string;
};

type Split = {
  id: string;
  title: string;
  totalMinor: number;
  currency: string;
  splitMode: string;
  inviteCode: string;
  status: string;
  members: Member[];
};

type DraftMember = { displayName: string; email: string; role: "payer" | "member" };

export default function SplitsPage() {
  const [rows, setRows] = useState<Split[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [title, setTitle] = useState("");
  const [total, setTotal] = useState(0);
  const [currency, setCurrency] = useState("AED");
  const [members, setMembers] = useState<DraftMember[]>([
    { displayName: "Me", email: "", role: "payer" },
    { displayName: "", email: "", role: "member" },
  ]);

  const equalShare = useMemo(() => {
    if (!total || members.length === 0) return 0;
    return total / members.length;
  }, [total, members.length]);

  async function load() {
    const res = await fetch("/api/client/splits");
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
    const res = await fetch("/api/client/splits", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        title,
        total,
        currency,
        splitMode: "equal",
        notify: true,
        members: members
          .filter((m) => m.displayName.trim())
          .map((m) => ({
            displayName: m.displayName.trim(),
            email: m.email.trim() || undefined,
            role: m.role,
          })),
      }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setTitle("");
    setTotal(0);
    setMembers([
      { displayName: "Me", email: "", role: "payer" },
      { displayName: "", email: "", role: "member" },
    ]);
    if (data.inviteUrl && navigator.clipboard) {
      await navigator.clipboard.writeText(data.inviteUrl).catch(() => undefined);
    }
    await load();
  }

  async function settle(splitId: string, memberId: string) {
    setSaving(true);
    const res = await fetch("/api/client/splits/settle", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ splitId, memberId }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    await load();
  }

  async function removeSplit(id: string) {
    if (!confirm("Delete this split?")) return;
    setSaving(true);
    const res = await fetch(`/api/client/splits?id=${id}`, { method: "DELETE" });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    await load();
  }

  function inviteUrl(code: string) {
    if (typeof window === "undefined") return `/split/${code}`;
    return `${window.location.origin}/split/${code}`;
  }

  return (
    <ModuleScaffold
      title="Split bills"
      subtitle="Pay once, split with friends via link · they get email + can settle or download the app"
    >
      {error ? <p className="text-[var(--danger)] text-sm">{error}</p> : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <FormCard title="New split" onSubmit={onSubmit} saving={saving}>
          <Field label="What was it?">
            <input
              className="input"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              placeholder="Dinner · Uber · Groceries"
              required
            />
          </Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Total paid">
              <input
                className="input"
                type="number"
                step="0.01"
                value={total || ""}
                onChange={(e) => setTotal(Number(e.target.value))}
                required
              />
            </Field>
            <Field label="Currency">
              <select
                className="input"
                value={currency}
                onChange={(e) => setCurrency(e.target.value)}
              >
                {["AED", "INR", "USD", "EUR"].map((c) => (
                  <option key={c} value={c}>
                    {c}
                  </option>
                ))}
              </select>
            </Field>
          </div>
          <p className="text-sm text-[var(--muted)]">
            Equal split ≈ {equalShare ? equalShare.toFixed(2) : "0.00"} each
            among {members.filter((m) => m.displayName.trim()).length || 0}{" "}
            people.
          </p>
          <div className="space-y-3">
            {members.map((m, i) => (
              <div key={i} className="grid gap-2 md:grid-cols-3">
                <input
                  className="input"
                  placeholder="Name"
                  value={m.displayName}
                  onChange={(e) => {
                    const next = [...members];
                    next[i] = { ...m, displayName: e.target.value };
                    setMembers(next);
                  }}
                  required={i < 2}
                />
                <input
                  className="input"
                  placeholder="Email (for invite)"
                  type="email"
                  value={m.email}
                  onChange={(e) => {
                    const next = [...members];
                    next[i] = { ...m, email: e.target.value };
                    setMembers(next);
                  }}
                />
                <select
                  className="input"
                  value={m.role}
                  onChange={(e) => {
                    const next = [...members];
                    next[i] = {
                      ...m,
                      role: e.target.value as "payer" | "member",
                    };
                    setMembers(next);
                  }}
                >
                  <option value="payer">Paid the bill</option>
                  <option value="member">Owes a share</option>
                </select>
              </div>
            ))}
            <button
              type="button"
              className="btn btn-ghost text-sm"
              onClick={() =>
                setMembers([
                  ...members,
                  { displayName: "", email: "", role: "member" },
                ])
              }
            >
              + Add person
            </button>
          </div>
        </FormCard>

        <div className="space-y-3">
          {rows.map((s) => (
            <div key={s.id} className="panel p-5 space-y-3">
              <div className="flex justify-between gap-3">
                <div>
                  <div className="font-semibold">{s.title}</div>
                  <div className="text-xs text-[var(--muted)] uppercase tracking-wider">
                    {s.status} · {s.splitMode}
                  </div>
                </div>
                <div className="text-right">
                  <div className="font-bold">
                    {money(s.totalMinor, s.currency)}
                  </div>
                  <button
                    type="button"
                    className="text-xs font-bold text-[var(--warn)]"
                    onClick={() => void removeSplit(s.id)}
                  >
                    Delete
                  </button>
                </div>
              </div>
              <div className="space-y-1">
                {s.members.map((m) => (
                  <div
                    key={m.id}
                    className="flex items-center justify-between gap-2 text-sm"
                  >
                    <span>
                      {m.displayName}
                      {m.role === "payer" ? " (paid)" : ""} ·{" "}
                      {money(m.shareMinor, s.currency)}
                    </span>
                    {m.status !== "settled" ? (
                      <button
                        type="button"
                        className="btn btn-ghost text-xs"
                        disabled={saving}
                        onClick={() => void settle(s.id, m.id)}
                      >
                        Mark paid
                      </button>
                    ) : (
                      <span className="text-[var(--muted)] text-xs">Settled</span>
                    )}
                  </div>
                ))}
              </div>
              <div className="flex flex-wrap gap-2">
                <a
                  className="btn btn-secondary text-sm"
                  href={inviteUrl(s.inviteCode)}
                  target="_blank"
                  rel="noreferrer"
                >
                  Open invite link
                </a>
                <button
                  type="button"
                  className="btn btn-ghost text-sm"
                  onClick={() =>
                    void navigator.clipboard.writeText(inviteUrl(s.inviteCode))
                  }
                >
                  Copy link
                </button>
              </div>
            </div>
          ))}
          {rows.length === 0 ? (
            <p className="panel p-5 text-sm text-[var(--muted)]">
              No splits yet. Create one, share the link — friends can settle
              online or download the app.
            </p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
