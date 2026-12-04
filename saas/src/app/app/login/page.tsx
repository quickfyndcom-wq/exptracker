"use client";

import { FormEvent, Suspense, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";

export default function ClientLoginPage() {
  return (
    <Suspense>
      <ClientLoginInner />
    </Suspense>
  );
}

function ClientLoginInner() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const next = searchParams.get("next") || "/app";
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    try {
      const res = await fetch("/api/auth/client-login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Login failed");
      router.push(next.startsWith("/") ? next : "/app");
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Login failed");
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
        <p className="text-xs font-extrabold uppercase tracking-[0.16em] text-[var(--brand-deep)] mb-3">
          Client dashboard
        </p>
        <h1 className="display text-3xl mb-2">Track your money</h1>
        <p className="text-sm text-[var(--muted)] mb-7">
          Enter your email and password. New here?{" "}
          <Link href="/landing#trial" className="font-bold text-[var(--brand-deep)]">
            Start a trial
          </Link>
          .
        </p>
        <label className="block text-sm font-bold mb-1.5">Email</label>
        <input
          className="input mb-4"
          type="email"
          autoComplete="username"
          placeholder="you@email.com"
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          required
        />
        <label className="block text-sm font-bold mb-1.5">Password</label>
        <input
          className="input mb-5"
          type="password"
          autoComplete="current-password"
          placeholder="Enter password"
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          required
        />
        {error && (
          <p className="mb-4 text-sm font-bold text-[var(--warn)]">{error}</p>
        )}
        <button className="btn btn-primary w-full" disabled={loading}>
          {loading ? "Signing in…" : "Open dashboard"}
        </button>
        <p className="text-sm text-[var(--muted)] mt-5 text-center">
          Super admin?{" "}
          <Link href="/login" className="font-bold text-[var(--brand-deep)]">
            Admin login
          </Link>
        </p>
      </form>
    </main>
  );
}
