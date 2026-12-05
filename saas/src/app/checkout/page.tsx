"use client";

import Link from "next/link";
import { FormEvent, Suspense, useMemo, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";
import { openRazorpayCheckout } from "@/lib/razorpay-checkout";
import type { BillingCycle } from "@/lib/billing";

const PLANS: Record<
  BillingCycle,
  { label: string; amount: string; major: string; unit: string; note: string; save?: string }
> = {
  monthly: {
    label: "Monthly",
    amount: "AED 29 / mo",
    major: "29",
    unit: "AED / month",
    note: "Billed every month · cancel anytime",
  },
  yearly: {
    label: "Yearly",
    amount: "AED 313.20 / yr",
    major: "313.20",
    unit: "AED / year",
    note: "Pay once · AED 26.10 / mo equivalent",
    save: "Save 10%",
  },
  two_year: {
    label: "2 years",
    amount: "AED 522 / 2 yr",
    major: "522",
    unit: "AED / 2 years",
    note: "Best value · ~AED 21.75 / mo",
    save: "Save 25%",
  },
};

const CYCLES: BillingCycle[] = ["monthly", "yearly", "two_year"];

export default function CheckoutPage() {
  return (
    <Suspense
      fallback={
        <main className="co">
          <p className="co-loading">Loading checkout…</p>
        </main>
      }
    >
      <CheckoutInner />
    </Suspense>
  );
}

function CheckoutInner() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const cycleParam = searchParams.get("cycle");
  const initial: BillingCycle =
    cycleParam === "yearly" ||
    cycleParam === "two_year" ||
    cycleParam === "monthly"
      ? cycleParam
      : "monthly";

  const [cycle, setCycle] = useState<BillingCycle>(initial);
  const plan = useMemo(() => PLANS[cycle], [cycle]);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [form, setForm] = useState({
    organizationName: "",
    name: "",
    email: "",
    password: "",
    country: "AE",
  });

  function selectCycle(next: BillingCycle) {
    setCycle(next);
    const url = new URL(window.location.href);
    url.searchParams.set("cycle", next);
    window.history.replaceState({}, "", url.toString());
  }

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const res = await fetch("/api/public/checkout", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ ...form, cycle, planCode: "starter" }),
      });
      const order = await res.json();
      if (!res.ok) throw new Error(order.error || "Checkout failed");

      if (order.licenseKey) {
        try {
          sessionStorage.setItem("fintrack_trial_license", order.licenseKey);
        } catch {
          /* ignore */
        }
      }

      await openRazorpayCheckout({
        key: order.keyId,
        amount: order.amount,
        currency: order.currency,
        name: "FinTrack",
        description: `${order.planName} · ${plan.label}`,
        order_id: order.orderId,
        prefill: order.prefill,
        theme: { color: "#0d9488" },
        handler: async (response) => {
          try {
            const verifyRes = await fetch("/api/billing/verify", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify(response),
            });
            const verify = await verifyRes.json();
            if (!verifyRes.ok) {
              throw new Error(verify.error || "Payment verify failed");
            }
            router.push(verify.redirectTo || "/app/billing?paid=1");
            router.refresh();
          } catch (err) {
            setError(
              err instanceof Error ? err.message : "Payment verify failed",
            );
            setSaving(false);
          }
        },
        modal: {
          ondismiss: () => {
            setSaving(false);
            setError(
              "Payment cancelled. Your account was created — sign in and open Billing to try again.",
            );
          },
        },
      });
    } catch (err) {
      setError(err instanceof Error ? err.message : "Checkout failed");
      setSaving(false);
    }
  }

  return (
    <main className="co">
      <aside className="co-stage" aria-hidden={false}>
        <div className="co-stage-mesh" />
        <div className="co-stage-inner">
          <Link href="/landing" className="co-stage-logo" aria-label="FinTrack">
            <BrandLogo onDark priority />
          </Link>
          <p className="co-stage-kicker">Gulf ↔ India · Web + mobile</p>
          <h1 className="co-stage-title">
            FinTrack
            <span>Unlock your money workspace</span>
          </h1>
          <p className="co-stage-lead">
            Multi-wallet finance for real life — wallets, remittances, budgets,
            and bills in one place.
          </p>

          <div className={`co-price co-price-${cycle}`} key={cycle}>
            {plan.save ? <span className="co-price-save">{plan.save}</span> : null}
            <p className="co-price-label">{plan.label}</p>
            <p className="co-price-amount">
              <em>{plan.major}</em> {plan.unit}
            </p>
            <p className="co-price-note">{plan.note}</p>
          </div>

          <ul className="co-perks">
            <li>Dashboard + mobile license key</li>
            <li>Secure Razorpay checkout</li>
            <li>Instant access after payment</li>
          </ul>
        </div>
      </aside>

      <section className="co-panel">
        <header className="co-panel-top">
          <Link href="/landing" className="co-panel-logo" aria-label="FinTrack">
            <BrandLogo />
          </Link>
          <Link href="/app/login" className="co-signin">
            Already have an account? <strong>Sign in</strong>
          </Link>
        </header>

        <div className="co-panel-body">
          <p className="co-eyebrow">Pay &amp; get access</p>
          <h2 className="co-heading">Checkout</h2>
          <p className="co-sub">
            Enter your details once. Razorpay opens next — account and payment
            in one step.
          </p>

          <div className="co-cycles" role="tablist" aria-label="Billing cycle">
            {CYCLES.map((c) => (
              <button
                key={c}
                type="button"
                role="tab"
                aria-selected={cycle === c}
                className={`co-cycle${cycle === c ? " is-on" : ""}`}
                onClick={() => selectCycle(c)}
              >
                {PLANS[c].label}
                {PLANS[c].save ? (
                  <span className="co-cycle-save">{PLANS[c].save}</span>
                ) : null}
              </button>
            ))}
          </div>

          <form className="co-form" onSubmit={(e) => void onSubmit(e)}>
            {error ? <p className="co-error">{error}</p> : null}

            <label className="co-field">
              <span>Organization / household</span>
              <input
                required
                placeholder="e.g. Al Noor Family"
                value={form.organizationName}
                onChange={(e) =>
                  setForm({ ...form, organizationName: e.target.value })
                }
              />
            </label>
            <div className="co-row">
              <label className="co-field">
                <span>Your name</span>
                <input
                  required
                  placeholder="Full name"
                  value={form.name}
                  onChange={(e) => setForm({ ...form, name: e.target.value })}
                />
              </label>
              <label className="co-field">
                <span>Country</span>
                <select
                  value={form.country}
                  onChange={(e) =>
                    setForm({ ...form, country: e.target.value })
                  }
                >
                  <option value="AE">United Arab Emirates</option>
                  <option value="IN">India</option>
                  <option value="SA">Saudi Arabia</option>
                  <option value="QA">Qatar</option>
                  <option value="OTHER">Other</option>
                </select>
              </label>
            </div>
            <label className="co-field">
              <span>Email</span>
              <input
                type="email"
                required
                autoComplete="email"
                placeholder="you@email.com"
                value={form.email}
                onChange={(e) => setForm({ ...form, email: e.target.value })}
              />
            </label>
            <label className="co-field">
              <span>Password (min 6)</span>
              <input
                type="password"
                required
                minLength={6}
                autoComplete="new-password"
                placeholder="Create a password"
                value={form.password}
                onChange={(e) => setForm({ ...form, password: e.target.value })}
              />
            </label>

            <button type="submit" className="co-pay" disabled={saving}>
              <span>{saving ? "Opening Razorpay…" : `Pay ${plan.amount}`}</span>
              {!saving ? <span className="co-pay-arrow" aria-hidden>→</span> : null}
            </button>
          </form>

          <p className="co-foot">
            Prefer to try first?{" "}
            <Link href="/landing#trial">Start a free 7-day trial</Link>
          </p>
        </div>
      </section>
    </main>
  );
}
