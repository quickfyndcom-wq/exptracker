"use client";

import { Suspense, useCallback, useEffect, useState } from "react";
import { useSearchParams } from "next/navigation";
import { ModuleScaffold } from "@/components/client/ModuleScaffold";
import { openRazorpayCheckout } from "@/lib/razorpay-checkout";
import type { BillingCycle } from "@/lib/billing";

type PricingRow = {
  planCode: string;
  planName: string;
  cycle: BillingCycle;
  label: string;
  amount: number;
  currency: string;
  description?: string | null;
};

type StatusPayload = {
  razorpayReady: boolean;
  organizationStatus: string;
  trialDays?: number;
  plans?: Array<{
    code: string;
    name: string;
    description: string | null;
    priceMonthly: number;
    currency: string;
    trialDays: number;
    isTrial: boolean;
  }>;
  subscription: {
    status: string;
    billingCycle: string;
    startsAt: string;
    endsAt: string | null;
    trialEndsAt: string | null;
    plan: { code: string; name: string; currency: string };
  } | null;
  pricing: PricingRow[];
  recentPayments: Array<{
    id: string;
    status: string;
    billingCycle: string;
    amountMinor: number;
    currency: string;
    razorpayPaymentId: string | null;
    createdAt: string;
  }>;
};

function formatMoney(amount: number, currency: string) {
  try {
    return new Intl.NumberFormat("en-AE", {
      style: "currency",
      currency,
      maximumFractionDigits: 2,
    }).format(amount);
  } catch {
    return `${currency} ${amount.toFixed(2)}`;
  }
}

export default function BillingPage() {
  return (
    <Suspense
      fallback={
        <ModuleScaffold title="Billing" subtitle="Loading…">
          <p className="text-sm text-[var(--muted)]">Loading…</p>
        </ModuleScaffold>
      }
    >
      <BillingPageInner />
    </Suspense>
  );
}

function BillingPageInner() {
  const searchParams = useSearchParams();
  const [data, setData] = useState<StatusPayload | null>(null);
  const [loading, setLoading] = useState(true);
  const [paying, setPaying] = useState<BillingCycle | null>(null);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetch("/api/billing/status");
      const json = await res.json();
      if (!res.ok) throw new Error(json.error || "Failed to load billing");
      setData(json);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to load billing");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  useEffect(() => {
    if (searchParams.get("paid") === "1") {
      setMessage("Payment successful. Your subscription is active.");
    }
    if (searchParams.get("expired") === "1") {
      setMessage(
        "Your free trial has ended. Pick a plan below to unlock FinTrack again.",
      );
    }
    const cycle = searchParams.get("cycle");
    if (
      cycle === "monthly" ||
      cycle === "yearly" ||
      cycle === "two_year"
    ) {
      // Prefill intent only — user still clicks Pay
      setMessage(`Selected plan: ${cycle.replace("_", " ")}. Click Pay to continue.`);
    }
  }, [searchParams]);

  async function pay(cycle: BillingCycle, planCode: string) {
    setPaying(cycle);
    setError(null);
    setMessage(null);
    try {
      const res = await fetch("/api/billing/create-order", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ cycle, planCode }),
      });
      const order = await res.json();
      if (!res.ok) throw new Error(order.error || "Could not start payment");

      await openRazorpayCheckout({
        key: order.keyId,
        amount: order.amount,
        currency: order.currency,
        name: "FinTrack",
        description: `${order.planName} · ${cycle.replace("_", " ")}`,
        order_id: order.orderId,
        prefill: order.prefill,
        theme: { color: "#2563eb" },
        handler: async (response) => {
          try {
            const verifyRes = await fetch("/api/billing/verify", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify(response),
            });
            const verify = await verifyRes.json();
            if (!verifyRes.ok) {
              throw new Error(verify.error || "Verification failed");
            }
            setMessage(verify.message || "Payment successful");
            await load();
          } catch (e) {
            setError(
              e instanceof Error ? e.message : "Payment verify failed",
            );
          } finally {
            setPaying(null);
          }
        },
        modal: {
          ondismiss: () => setPaying(null),
        },
      });
    } catch (e) {
      setError(e instanceof Error ? e.message : "Payment failed");
      setPaying(null);
    }
  }

  const preferred = searchParams.get("cycle");
  const preferredPlan = searchParams.get("plan");

  return (
    <ModuleScaffold
      title="Billing"
      subtitle={
        searchParams.get("expired") === "1"
          ? "Trial ended — you're on Free (limited). Upgrade to Starter, Pro, or Business for full access."
          : "7-day full trial, then Free (limited) or subscribe · Starter · Pro · Business"
      }
    >
      {loading ? <p className="text-sm text-[var(--muted)]">Loading…</p> : null}
      {error ? (
        <p className="mb-4 rounded-lg border border-rose-200 bg-rose-50 px-3 py-2 text-sm text-rose-800">
          {error}
        </p>
      ) : null}
      {message ? (
        <p className="mb-4 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-sm text-emerald-900">
          {message}
        </p>
      ) : null}

      {data ? (
        <div className="space-y-6">
          <section className="rounded-xl border border-[var(--line)] bg-white p-5">
            <h2 className="display text-xl mb-2">Current plan</h2>
            {data.subscription ? (
              <dl className="grid gap-2 text-sm sm:grid-cols-2">
                <div>
                  <dt className="text-[var(--muted)]">Plan</dt>
                  <dd className="font-semibold">{data.subscription.plan.name}</dd>
                </div>
                <div>
                  <dt className="text-[var(--muted)]">Status</dt>
                  <dd className="font-semibold">
                    {data.subscription.status} · org {data.organizationStatus}
                  </dd>
                </div>
                <div>
                  <dt className="text-[var(--muted)]">Billing cycle</dt>
                  <dd className="font-semibold">
                    {data.subscription.billingCycle}
                  </dd>
                </div>
                <div>
                  <dt className="text-[var(--muted)]">
                    {data.subscription.status === "TRIALING"
                      ? "Trial ends"
                      : "Renews / ends"}
                  </dt>
                  <dd className="font-semibold">
                    {data.subscription.status === "TRIALING" &&
                    data.subscription.trialEndsAt
                      ? new Date(
                          data.subscription.trialEndsAt,
                        ).toLocaleString()
                      : data.subscription.endsAt
                        ? new Date(data.subscription.endsAt).toLocaleDateString()
                        : "—"}
                  </dd>
                </div>
              </dl>
            ) : (
              <p className="text-sm text-[var(--muted)]">No subscription yet.</p>
            )}
            {!data.razorpayReady ? (
              <p className="mt-3 text-sm text-amber-800 bg-amber-50 border border-amber-200 rounded-lg px-3 py-2">
                Razorpay keys are not set on the server. Add{" "}
                <code>RAZORPAY_KEY_ID</code> and{" "}
                <code>RAZORPAY_KEY_SECRET</code> from the{" "}
                <a
                  className="underline"
                  href="https://razorpay.com/docs/payments/dashboard/account-settings/api-keys/"
                  target="_blank"
                  rel="noreferrer"
                >
                  Razorpay API Keys
                </a>{" "}
                page.
              </p>
            ) : null}
          </section>

          {data.plans && data.plans.length > 0 ? (
            <section className="rounded-xl border border-[var(--line)] bg-white p-5">
              <h2 className="display text-xl mb-3">All plans</h2>
              <div className="grid gap-3 md:grid-cols-2 lg:grid-cols-3">
                {data.plans.map((p) => (
                  <div
                    key={p.code}
                    className="rounded-lg border border-[var(--line)] p-4 text-sm"
                  >
                    <p className="font-extrabold">{p.name}</p>
                    <p className="text-[var(--muted)] mt-1">
                      {p.isTrial
                        ? `${p.trialDays || data.trialDays || 7}-day full access`
                        : p.priceMonthly <= 0
                          ? "Forever · limited"
                          : `${formatMoney(p.priceMonthly, p.currency)} / mo`}
                    </p>
                    <p className="mt-2 text-xs text-[var(--muted)]">
                      {p.description}
                    </p>
                  </div>
                ))}
              </div>
            </section>
          ) : null}

          <section>
            <h2 className="display text-xl mb-3">Subscribe (paid)</h2>
            <div className="grid gap-4 md:grid-cols-3">
              {data.pricing.map((row) => {
                const highlight =
                  preferred === row.cycle &&
                  (!preferredPlan || preferredPlan === row.planCode);
                return (
                  <article
                    key={`${row.planCode}-${row.cycle}`}
                    className={`rounded-xl border bg-white p-5 ${
                      highlight
                        ? "border-blue-400 shadow-md ring-2 ring-blue-100"
                        : "border-[var(--line)]"
                    }`}
                  >
                    <p className="text-xs uppercase tracking-wider text-[var(--muted)]">
                      {row.label}
                    </p>
                    <p className="display text-2xl mt-1">
                      {formatMoney(row.amount, row.currency)}
                    </p>
                    <p className="text-xs text-[var(--muted)] mt-1 mb-4">
                      {row.cycle === "monthly"
                        ? "Billed every month"
                        : row.cycle === "yearly"
                          ? "10% off · pay once a year"
                          : "25% off · best value"}
                    </p>
                    <button
                      type="button"
                      className="w-full rounded-lg bg-[#2563eb] px-3 py-2.5 text-sm font-semibold text-white disabled:opacity-60"
                      disabled={!data.razorpayReady || paying !== null}
                      onClick={() => void pay(row.cycle, row.planCode)}
                    >
                      {paying === row.cycle
                        ? "Opening Checkout…"
                        : `Pay ${row.planName}`}
                    </button>
                  </article>
                );
              })}
            </div>
          </section>

          {data.recentPayments.length > 0 ? (
            <section className="rounded-xl border border-[var(--line)] bg-white p-5">
              <h2 className="display text-xl mb-3">Recent payments</h2>
              <ul className="divide-y divide-[var(--line)] text-sm">
                {data.recentPayments.map((p) => (
                  <li
                    key={p.id}
                    className="flex flex-wrap items-center justify-between gap-2 py-2"
                  >
                    <span>
                      {p.billingCycle} · {p.status}
                      {p.razorpayPaymentId ? (
                        <span className="text-[var(--muted)]">
                          {" "}
                          · {p.razorpayPaymentId}
                        </span>
                      ) : null}
                    </span>
                    <span className="font-medium">
                      {formatMoney(p.amountMinor / 100, p.currency)}
                    </span>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
        </div>
      ) : null}
    </ModuleScaffold>
  );
}
