"use client";

import { FormEvent, Suspense, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";
import { signInWithGoogleIdToken } from "@/lib/firebase";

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
  const [info, setInfo] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [googleLoading, setGoogleLoading] = useState(false);
  const [forgotLoading, setForgotLoading] = useState(false);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    setInfo(null);
    try {
      const res = await fetch("/api/auth/client-login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Login failed");
      if (data.mustResetPassword) {
        router.push("/app/account?reset=1");
      } else {
        const dest = next.startsWith("/") ? next : "/app";
        router.push(data.redirectTo || dest);
      }
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Login failed");
    } finally {
      setLoading(false);
    }
  }

  async function onForgot() {
    if (!email.trim()) {
      setError("Enter your email above, then tap Forgot password");
      return;
    }
    setForgotLoading(true);
    setError(null);
    setInfo(null);
    try {
      const res = await fetch("/api/auth/forgot-password", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Could not send reset email");
      setInfo(
        "If that email is registered, we sent a reset link. Check your inbox.",
      );
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not send reset email");
    } finally {
      setForgotLoading(false);
    }
  }

  async function onGoogle() {
    setGoogleLoading(true);
    setError(null);
    try {
      const idToken = await signInWithGoogleIdToken();
      const res = await fetch("/api/auth/google", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ idToken }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Google sign-in failed");
      if (data.licenseKey) {
        try {
          sessionStorage.setItem("fintrack_trial_license", data.licenseKey);
        } catch {
          /* ignore */
        }
      }
      router.push(next.startsWith("/") ? next : "/app");
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Google sign-in failed");
    } finally {
      setGoogleLoading(false);
    }
  }

  const busy = loading || googleLoading || forgotLoading;

  return (
    <main className="min-h-screen grid place-items-center p-6">
      <div className="panel w-full max-w-md p-8 fade-up">
        <div className="mb-6">
          <BrandLogo />
        </div>
        <p className="text-xs font-extrabold uppercase tracking-[0.16em] text-[var(--brand-deep)] mb-3">
          Client dashboard
        </p>
        <h1 className="display text-3xl mb-2">Track your money</h1>
        <p className="text-sm text-[var(--muted)] mb-7">
          Sign in with Google or email. New here?{" "}
          <Link href="/landing#trial" className="font-bold text-[var(--brand-deep)]">
            Start a trial
          </Link>
          .{" "}
          <Link href="/privacy" className="underline text-[var(--muted)]">
            Privacy Policy
          </Link>
        </p>

        <button
          type="button"
          className="btn w-full mb-5 flex items-center justify-center gap-3 bg-white text-[var(--ink)] border border-[var(--line)] hover:bg-[var(--wash)]"
          disabled={busy}
          onClick={() => void onGoogle()}
        >
          <GoogleMark />
          {googleLoading ? "Connecting Google…" : "Continue with Google"}
        </button>

        <div className="flex items-center gap-3 mb-5">
          <div className="h-px flex-1 bg-[var(--line)]" />
          <span className="text-xs font-bold uppercase tracking-wider text-[var(--muted)]">
            or email
          </span>
          <div className="h-px flex-1 bg-[var(--line)]" />
        </div>

        <form onSubmit={onSubmit}>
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
          <div className="flex items-center justify-between mb-1.5">
            <label className="block text-sm font-bold">Password</label>
            <button
              type="button"
              className="text-xs font-bold text-[var(--brand-deep)]"
              disabled={busy}
              onClick={() => void onForgot()}
            >
              {forgotLoading ? "Sending…" : "Forgot password?"}
            </button>
          </div>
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
          {info && (
            <p className="mb-4 text-sm font-bold text-[var(--brand-deep)]">{info}</p>
          )}
          <button className="btn btn-primary w-full" disabled={busy}>
            {loading ? "Signing in…" : "Open dashboard"}
          </button>
        </form>
        <p className="text-sm text-[var(--muted)] mt-5 text-center">
          Super admin?{" "}
          <Link href="/login" className="font-bold text-[var(--brand-deep)]">
            Admin login
          </Link>
        </p>
      </div>
    </main>
  );
}

function GoogleMark() {
  return (
    <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden>
      <path
        fill="#FFC107"
        d="M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.3 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.1 8 3l5.7-5.7C34.2 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.7-.4-3.5z"
      />
      <path
        fill="#FF3D00"
        d="M6.3 14.7l6.6 4.8C14.7 16.1 19 13 24 13c3.1 0 5.8 1.1 8 3l5.7-5.7C34.2 6.1 29.3 4 24 4 16.3 4 9.6 8.3 6.3 14.7z"
      />
      <path
        fill="#4CAF50"
        d="M24 44c5.2 0 10-2 13.6-5.2l-6.3-5.2C29.2 35.3 26.7 36 24 36c-5.3 0-9.7-3.3-11.3-8l-6.5 5C9.5 39.6 16.2 44 24 44z"
      />
      <path
        fill="#1976D2"
        d="M43.6 20.5H42V20H24v8h11.3c-.8 2.2-2.3 4.1-4.2 5.5l.1.1 6.3 5.2C39.2 36.9 44 32 44 24c0-1.3-.1-2.7-.4-3.5z"
      />
    </svg>
  );
}
