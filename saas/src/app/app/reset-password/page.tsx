"use client";

import { FormEvent, Suspense, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";

export default function ResetPasswordPage() {
  return (
    <Suspense>
      <ResetPasswordInner />
    </Suspense>
  );
}

function ResetPasswordInner() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const token = searchParams.get("token") || "";
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [ok, setOk] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setOk(null);
    if (password.length < 6) {
      setError("Password must be at least 6 characters");
      return;
    }
    if (password !== confirm) {
      setError("Passwords do not match");
      return;
    }
    if (!token) {
      setError("Missing reset token. Use the link from your email.");
      return;
    }
    setLoading(true);
    try {
      const res = await fetch("/api/auth/reset-password", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ token, password }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Reset failed");
      setOk("Password updated. Redirecting to sign in…");
      setTimeout(() => router.push("/app/login"), 1200);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Reset failed");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="min-h-screen grid place-items-center p-6">
      <form onSubmit={onSubmit} className="panel w-full max-w-md p-8 fade-up">
        <div className="mb-6">
          <BrandLogo />
        </div>
        <h1 className="display text-3xl mb-2">Set a new password</h1>
        <p className="text-sm text-[var(--muted)] mb-7">
          Choose a password for your FinTrack client dashboard.
        </p>
        <label className="block text-sm font-bold mb-1.5">New password</label>
        <input
          className="input mb-4"
          type="password"
          autoComplete="new-password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          required
          minLength={6}
        />
        <label className="block text-sm font-bold mb-1.5">Confirm password</label>
        <input
          className="input mb-5"
          type="password"
          autoComplete="new-password"
          value={confirm}
          onChange={(e) => setConfirm(e.target.value)}
          required
          minLength={6}
        />
        {error && (
          <p className="mb-4 text-sm font-bold text-[var(--warn)]">{error}</p>
        )}
        {ok && (
          <p className="mb-4 text-sm font-bold text-[var(--brand-deep)]">{ok}</p>
        )}
        <button className="btn btn-primary w-full" disabled={loading}>
          {loading ? "Saving…" : "Update password"}
        </button>
        <p className="text-sm text-[var(--muted)] mt-5 text-center">
          <Link href="/app/login" className="font-bold text-[var(--brand-deep)]">
            Back to sign in
          </Link>
        </p>
      </form>
    </main>
  );
}
