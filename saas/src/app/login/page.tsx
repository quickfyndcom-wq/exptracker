"use client";

import { FormEvent, useState } from "react";
import { useRouter } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    try {
      const res = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Login failed");
      router.push("/admin");
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Login failed");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="min-h-screen grid lg:grid-cols-2">
      <section
        className="relative hidden lg:flex flex-col justify-between p-12 overflow-hidden"
        style={{ background: "var(--sidebar)", color: "white" }}
      >
        <div
          className="absolute inset-0 pointer-events-none"
          style={{
            background:
              "radial-gradient(500px 280px at 20% 20%, rgba(30,211,176,0.35), transparent 60%), radial-gradient(420px 260px at 90% 80%, rgba(244,184,96,0.25), transparent 55%)",
          }}
        />
        <div className="relative">
          <div>
            <BrandLogo onDark className="brand-logo-lg" />
          </div>
        </div>
        <div className="relative max-w-md fade-up">
          <p className="text-sm uppercase tracking-[0.2em] text-[rgba(215,235,230,0.55)] mb-4">
            Client subscriptions
          </p>
          <h1 className="display text-5xl leading-[1.05]">
            Sell access.
            <br />
            Control every key.
          </h1>
          <p className="mt-5 text-[rgba(215,235,230,0.72)] text-lg leading-relaxed">
            Issue plans, onboard client orgs, and unlock FinTrack on their
            devices from one calm admin surface.
          </p>
        </div>
        <div className="relative flex gap-8 text-sm text-[rgba(215,235,230,0.55)]">
          <div>
            <div className="text-white font-bold text-xl">Plans</div>
            Starter & Business
          </div>
          <div>
            <div className="text-white font-bold text-xl">Licenses</div>
            Device unlock keys
          </div>
        </div>
      </section>

      <section className="grid place-items-center p-6">
        <form
          onSubmit={onSubmit}
          className="panel w-full max-w-md p-8 fade-up"
        >
          <div className="lg:hidden mb-6">
            <BrandLogo />
          </div>
          <p className="text-xs font-extrabold uppercase tracking-[0.16em] text-[var(--brand-deep)] mb-3">
            Super admin
          </p>
          <h2 className="display text-3xl mb-2">Welcome back</h2>
          <p className="text-sm text-[var(--muted)] mb-7">
            Sign in to manage subscriptions and app access.
          </p>
          <label className="block text-sm font-bold mb-1.5">Email</label>
          <input
            className="input mb-4"
            type="email"
            autoComplete="username"
            placeholder="you@company.com"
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
            {loading ? "Signing in…" : "Enter dashboard"}
          </button>
          <p className="text-sm text-[var(--muted)] mt-5 text-center">
            Client org user?{" "}
            <a href="/app/login" className="font-bold text-[var(--brand-deep)]">
              Client dashboard login
            </a>
          </p>
        </form>
      </section>
    </main>
  );
}
