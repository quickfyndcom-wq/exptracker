"use client";

import Link from "next/link";
import { useEffect, useMemo, useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import type { OrgEntitlement } from "@/lib/entitlement";

function formatRemaining(endsAtIso: string | null, now: number) {
  if (!endsAtIso) return null;
  const end = new Date(endsAtIso).getTime();
  const ms = end - now;
  if (ms <= 0) return { expired: true as const };

  const totalSec = Math.floor(ms / 1000);
  const days = Math.floor(totalSec / 86400);
  const hours = Math.floor((totalSec % 86400) / 3600);
  const mins = Math.floor((totalSec % 3600) / 60);
  const secs = totalSec % 60;

  return { expired: false as const, days, hours, mins, secs };
}

export function TrialAccessBanner({
  onLockChange,
}: {
  onLockChange?: (locked: boolean) => void;
}) {
  const pathname = usePathname();
  const router = useRouter();
  const [entitlement, setEntitlement] = useState<OrgEntitlement | null>(null);
  const [now, setNow] = useState(() => Date.now());
  const [license, setLicense] = useState<string | null>(null);

  useEffect(() => {
    try {
      setLicense(sessionStorage.getItem("fintrack_trial_license"));
    } catch {
      /* ignore */
    }
  }, []);

  useEffect(() => {
    let cancelled = false;
    void (async () => {
      try {
        const res = await fetch("/api/client/entitlement");
        const data = await res.json();
        if (!cancelled && res.ok) setEntitlement(data);
      } catch {
        /* ignore */
      }
    })();
    return () => {
      cancelled = true;
    };
  }, [pathname]);

  useEffect(() => {
    if (entitlement?.status !== "trialing") return;
    const id = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(id);
  }, [entitlement?.status]);

  const remaining = useMemo(
    () => formatRemaining(entitlement?.trialEndsAt ?? null, now),
    [entitlement?.trialEndsAt, now],
  );

  const onBilling =
    pathname === "/app/billing" || pathname.startsWith("/app/billing/");
  const onAccount =
    pathname === "/app/account" || pathname.startsWith("/app/account/");

  const locked =
    !!entitlement &&
    (!entitlement.accessAllowed || entitlement.status === "expired") &&
    entitlement.mustPay;

  useEffect(() => {
    onLockChange?.(locked && !onBilling && !onAccount);
  }, [locked, onBilling, onAccount, onLockChange]);

  useEffect(() => {
    if (!locked) return;
    if (onBilling || onAccount) return;
    router.replace("/app/billing?expired=1");
  }, [locked, onBilling, onAccount, router]);

  if (!entitlement) return null;

  // Full-screen style paywall strip when expired (billing page still usable)
  if (locked || (remaining && remaining.expired)) {
    if (onBilling || onAccount) {
      return (
        <div className="trial-banner is-expired fade-up" role="alert">
          <div>
            <strong>Your free trial has ended.</strong> Choose a plan on Billing
            to unlock the full dashboard again — wallets, bills, reports, and
            the mobile app.
          </div>
          {!onBilling ? (
            <Link href="/app/billing?expired=1" className="btn btn-primary">
              Go to billing
            </Link>
          ) : null}
        </div>
      );
    }
    return (
      <div className="trial-paywall fade-up" role="alert">
        <div className="trial-paywall-card">
          <p className="trial-kicker">Trial ended</p>
          <h2>Pay to continue using FinTrack</h2>
          <p>
            Your 3-day free trial is over. Subscribe from{" "}
            <strong>AED 29 / month</strong> to keep full access on web and
            mobile.
          </p>
          <Link href="/app/billing?expired=1" className="btn btn-primary">
            Go to billing
          </Link>
        </div>
      </div>
    );
  }

  if (entitlement.status !== "trialing" || !remaining || remaining.expired) {
    return null;
  }

  const pad = (n: number) => String(n).padStart(2, "0");

  return (
    <div className="trial-banner is-trial fade-up">
      <div className="trial-banner-copy">
        <strong>Free trial — full access</strong>
        <span>
          {remaining.days > 0
            ? `${remaining.days}d ${pad(remaining.hours)}h ${pad(remaining.mins)}m left`
            : `${pad(remaining.hours)}:${pad(remaining.mins)}:${pad(remaining.secs)} left`}
          {entitlement.trialEndsAt
            ? ` · ends ${new Date(entitlement.trialEndsAt).toLocaleString()}`
            : ""}
          {license ? (
            <>
              {" "}
              · Mobile license: <code className="display text-sm">{license}</code>
            </>
          ) : null}
        </span>
      </div>
      <div className="trial-banner-actions">
        <div className="trial-countdown" aria-label="Trial time remaining">
          {remaining.days > 0 ? (
            <>
              <span>
                <em>{remaining.days}</em>d
              </span>
              <span>
                <em>{pad(remaining.hours % 24)}</em>h
              </span>
              <span>
                <em>{pad(remaining.mins)}</em>m
              </span>
            </>
          ) : (
            <>
              <span>
                <em>{pad(remaining.hours)}</em>h
              </span>
              <span>
                <em>{pad(remaining.mins)}</em>m
              </span>
              <span>
                <em>{pad(remaining.secs)}</em>s
              </span>
            </>
          )}
        </div>
        {!onBilling ? (
          <Link href="/app/billing" className="btn btn-secondary">
            Upgrade now
          </Link>
        ) : null}
      </div>
    </div>
  );
}
