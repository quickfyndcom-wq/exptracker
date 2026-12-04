"use client";

import { FormEvent, Suspense, useEffect, useState } from "react";
import { useSearchParams } from "next/navigation";

export default function AccountPage() {
  return (
    <Suspense>
      <AccountInner />
    </Suspense>
  );
}

function AccountInner() {
  const searchParams = useSearchParams();
  const forceReset = searchParams.get("reset") === "1";
  const [me, setMe] = useState<{
    email: string;
    name: string;
    organizationName: string;
    mustResetPassword: boolean;
  } | null>(null);
  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [ok, setOk] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    void (async () => {
      const res = await fetch("/api/client/me");
      const data = await res.json();
      if (res.ok) setMe(data);
    })();
  }, []);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setOk(null);
    if (newPassword.length < 6) {
      setError("New password must be at least 6 characters");
      return;
    }
    if (newPassword !== confirm) {
      setError("Passwords do not match");
      return;
    }
    setSaving(true);
    try {
      const res = await fetch("/api/client/change-password", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          currentPassword: currentPassword || undefined,
          newPassword,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Update failed");
      setOk("Password updated");
      setCurrentPassword("");
      setNewPassword("");
      setConfirm("");
      setMe((m) => (m ? { ...m, mustResetPassword: false } : m));
    } catch (err) {
      setError(err instanceof Error ? err.message : "Update failed");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="space-y-7 max-w-2xl">
      <div>
        <p className="module-kicker">Settings</p>
        <h1 className="display text-4xl mt-1">Account</h1>
        <p className="text-[var(--muted)] mt-1">
          Profile and password for {me?.organizationName ?? "your organization"}.
        </p>
      </div>

      {(forceReset || me?.mustResetPassword) && (
        <div className="panel p-5 border border-[var(--warn)] bg-[rgba(226,92,74,0.06)]">
          <p className="font-bold">Please set a new password</p>
          <p className="text-sm text-[var(--muted)] mt-1">
            You signed in with a temporary invite password. Choose your own
            password below before continuing.
          </p>
        </div>
      )}

      <div className="panel p-6 flex items-center gap-4">
        <span
          className="grid place-items-center h-14 w-14 rounded-2xl text-lg font-bold shrink-0"
          style={{
            background: "linear-gradient(135deg, #5eead4, #38bdf8)",
            color: "#042f2e",
          }}
          aria-hidden
        >
          {(me?.name?.trim()?.[0] || "U").toUpperCase()}
        </span>
        <div className="min-w-0">
          <p className="text-sm text-[var(--muted)]">Signed in as</p>
          <p className="font-extrabold text-lg truncate">{me?.name ?? "…"}</p>
          <p className="text-sm truncate">{me?.email ?? ""}</p>
        </div>
      </div>

      <form onSubmit={onSubmit} className="panel p-6 space-y-4">
        <h2 className="font-extrabold text-lg">Change password</h2>
        <div>
          <label className="block text-sm font-bold mb-1">Current password</label>
          <input
            className="input"
            type="password"
            autoComplete="current-password"
            value={currentPassword}
            onChange={(e) => setCurrentPassword(e.target.value)}
            required
          />
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">New password</label>
          <input
            className="input"
            type="password"
            autoComplete="new-password"
            value={newPassword}
            onChange={(e) => setNewPassword(e.target.value)}
            required
            minLength={6}
          />
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Confirm new password</label>
          <input
            className="input"
            type="password"
            autoComplete="new-password"
            value={confirm}
            onChange={(e) => setConfirm(e.target.value)}
            required
            minLength={6}
          />
        </div>
        {error && <p className="text-sm font-bold text-[var(--warn)]">{error}</p>}
        {ok && <p className="text-sm font-bold text-[var(--brand-deep)]">{ok}</p>}
        <button className="btn btn-primary" disabled={saving}>
          {saving ? "Saving…" : "Update password"}
        </button>
      </form>
    </div>
  );
}
