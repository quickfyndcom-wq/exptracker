"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { format } from "date-fns";
import {
  buildCategorySpend,
  buildTrend,
  groupHistory,
  Period,
  periodRange,
  sumByType,
  type DashTx,
} from "@/lib/dashboard-stats";
import { formatMoney } from "@/lib/money";
import {
  CategoryChart,
  CompareChart,
  TrendChart,
  WalletMixChart,
} from "@/components/client/DashboardCharts";
import { DueAlertsBanner } from "@/components/client/DueAlertsBanner";
import { useMounted } from "@/hooks/useMounted";

type Wallet = {
  id: string;
  name: string;
  type: string;
  bankName: string | null;
  currency: string;
  balanceMinor: number;
  colorHex: string;
};

const periods: { id: Period; label: string }[] = [
  { id: "day", label: "Day" },
  { id: "week", label: "Week" },
  { id: "month", label: "Month" },
  { id: "year", label: "Year" },
];

type BudgetCard = {
  id: string;
  name: string;
  limitMinor: number;
  spentMinor: number;
  currency: string;
};

type SavingsCard = {
  id: string;
  name: string;
  targetMinor: number;
  savedMinor: number;
  currency: string;
};

export function ClientDashboard({
  userName,
  orgName,
  wallets,
  transactions,
  budgets = [],
  savingsGoals = [],
}: {
  userName: string;
  orgName: string;
  wallets: Wallet[];
  transactions: DashTx[];
  budgets?: BudgetCard[];
  savingsGoals?: SavingsCard[];
}) {
  const mounted = useMounted();
  const [period, setPeriod] = useState<Period>("month");
  const [hide, setHide] = useState(false);
  const [trialLicense, setTrialLicense] = useState<string | null>(null);

  useEffect(() => {
    try {
      const key = sessionStorage.getItem("fintrack_trial_license");
      if (key) setTrialLicense(key);
    } catch {
      /* ignore */
    }
  }, []);

  const filtered = useMemo(() => {
    const { from, to } = periodRange(period);
    return transactions.filter((tx) => {
      const d = new Date(tx.occurredAt);
      return d >= from && d <= to;
    });
  }, [transactions, period]);

  const income = sumByType(filtered, "income");
  const expense = sumByType(filtered, "expense");
  const left = income - expense;
  const netWorth = wallets.reduce((s, w) => s + w.balanceMinor, 0);
  const trend = useMemo(() => buildTrend(filtered, period), [filtered, period]);
  const categories = useMemo(() => buildCategorySpend(filtered), [filtered]);
  const history = useMemo(() => groupHistory(filtered).slice(0, 8), [filtered]);
  const walletMix = useMemo(() => {
    const palette = ["#0d9488", "#2563eb", "#e11d48", "#d97706", "#0891b2", "#059669"];
    return wallets
      .filter((w) => w.balanceMinor > 0)
      .map((w, i) => ({
        name: w.name,
        color: w.colorHex || palette[i % palette.length],
        value: w.balanceMinor / 100,
      }));
  }, [wallets]);

  const mask = (value: string) => (hide ? "••••••" : value);
  const firstName = userName.split(" ")[0] || userName;

  const kpis = [
    {
      label: "Liquid balance",
      value: formatMoney(netWorth),
      hint: `${wallets.length} wallets`,
      tone: "mint",
    },
    {
      label: "Income",
      value: formatMoney(income),
      hint: `Selected ${period}`,
      tone: "teal",
    },
    {
      label: "Expenses",
      value: formatMoney(expense),
      hint: `Selected ${period}`,
      tone: "coral",
    },
    {
      label: "Left to spend",
      value: formatMoney(left),
      hint: "Income − expenses",
      tone: left >= 0 ? "gold" : "coral",
    },
  ];

  return (
    <div className="dash space-y-6">
      {trialLicense ? (
        <div className="dash-banner fade-up">
          <div>
            <strong>3-day trial started.</strong> After trial,{" "}
            <a href="/app/billing" className="underline font-semibold">
              pay with Razorpay
            </a>{" "}
            — from AED 29/month.
            <span className="dash-banner-key">
              {" "}
              Mobile license: <code className="display text-sm">{trialLicense}</code>
            </span>
          </div>
          <button
            type="button"
            className="dash-banner-dismiss"
            onClick={() => {
              try {
                sessionStorage.removeItem("fintrack_trial_license");
              } catch {
                /* ignore */
              }
              setTrialLicense(null);
            }}
          >
            Dismiss
          </button>
        </div>
      ) : null}

      <DueAlertsBanner />

      <section className="dash-hero fade-up">
        <div className="dash-hero-copy">
          <p className="dash-kicker">{orgName}</p>
          <p className="dash-hero-label">Total balance</p>
          <h1 className="dash-hero-amount display">{mask(formatMoney(netWorth))}</h1>
          <div className="dash-hero-meta">
            <span className="dash-pill is-up">Income {mask(formatMoney(income))}</span>
            <span className="dash-pill is-down">Spent {mask(formatMoney(expense))}</span>
            <span className="dash-pill is-quiet">Hi, {firstName}</span>
          </div>
        </div>
        <div className="dash-hero-actions">
          <button type="button" className="btn btn-ghost" onClick={() => setHide((v) => !v)}>
            {hide ? "Show amounts" : "Hide amounts"}
          </button>
          <Link href="/app/transactions" className="btn btn-primary">
            Add transaction
          </Link>
        </div>
        <div className="dash-hero-glow" aria-hidden />
      </section>

      <section className="dash-toolbar fade-up fade-up-delay-1">
        <div className="dash-seg" role="tablist" aria-label="Period">
          {periods.map((p) => (
            <button
              key={p.id}
              type="button"
              role="tab"
              aria-selected={period === p.id}
              onClick={() => setPeriod(p.id)}
              className={`dash-seg-btn${period === p.id ? " is-on" : ""}`}
            >
              {p.label}
            </button>
          ))}
        </div>
        <p className="dash-toolbar-note">
          {filtered.length} transactions this {period}
        </p>
      </section>

      <section className="dash-kpi-grid">
        {kpis.map((c, i) => (
          <article
            key={c.label}
            className={`dash-kpi tone-${c.tone} fade-up fade-up-delay-${i + 1}`}
          >
            <p className="dash-kpi-label">{c.label}</p>
            <p className="dash-kpi-value display">{mask(c.value)}</p>
            <p className="dash-kpi-hint">{c.hint}</p>
          </article>
        ))}
      </section>

      {(budgets.length > 0 || savingsGoals.length > 0) && (
        <section className="dash-split">
          <div className="dash-panel fade-up fade-up-delay-1">
            <div className="dash-panel-head">
              <h2>Budgets</h2>
              <Link href="/app/budgets">View all</Link>
            </div>
            {budgets.length === 0 ? (
              <p className="dash-empty">No budgets yet.</p>
            ) : (
              <div className="dash-stack">
                {budgets.map((b) => {
                  const pct =
                    b.limitMinor > 0
                      ? Math.round((b.spentMinor / b.limitMinor) * 100)
                      : 0;
                  return (
                    <div key={b.id} className="dash-meter">
                      <div className="dash-meter-row">
                        <span>{b.name}</span>
                        <span>{pct}%</span>
                      </div>
                      <div className="dash-meter-track">
                        <div
                          className={`dash-meter-fill${pct >= 90 ? " is-hot" : ""}`}
                          style={{ width: `${Math.min(pct, 100)}%` }}
                        />
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
          <div className="dash-panel fade-up fade-up-delay-2">
            <div className="dash-panel-head">
              <h2>Savings</h2>
              <Link href="/app/savings">View all</Link>
            </div>
            {savingsGoals.length === 0 ? (
              <p className="dash-empty">No goals yet.</p>
            ) : (
              <div className="dash-stack">
                {savingsGoals.map((g) => {
                  const pct =
                    g.targetMinor > 0
                      ? Math.round((g.savedMinor / g.targetMinor) * 100)
                      : 0;
                  return (
                    <div key={g.id} className="dash-meter">
                      <div className="dash-meter-row">
                        <span>{g.name}</span>
                        <span>
                          {mask(formatMoney(g.savedMinor, g.currency))} · {pct}%
                        </span>
                      </div>
                      <div className="dash-meter-track">
                        <div
                          className="dash-meter-fill is-save"
                          style={{ width: `${Math.min(pct, 100)}%` }}
                        />
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        </section>
      )}

      <section className="dash-wallets fade-up fade-up-delay-2">
        <div className="dash-wallets-track">
          {wallets.map((w, i) => {
            const palette = ["#0d9488", "#2563eb", "#e11d48", "#d97706", "#7c3aed"];
            const color = w.colorHex || palette[i % palette.length];
            return (
              <article
                key={w.id}
                className="dash-wallet"
                style={{ ["--wallet-color" as string]: color }}
              >
                <span className="dash-wallet-dot" style={{ background: color }} />
                <p className="dash-wallet-type">{w.bankName || w.type}</p>
                <h3>{w.name}</h3>
                <p className="dash-wallet-bal display">
                  {mask(formatMoney(w.balanceMinor, w.currency))}
                </p>
              </article>
            );
          })}
          <Link href="/app/wallets" className="dash-wallet is-add">
            <span>+</span>
            Add wallet
          </Link>
        </div>
      </section>

      <section className="dash-charts-grid fade-up fade-up-delay-3">
        <article className="dash-panel dash-chart">
          <div className="dash-panel-head">
            <div>
              <h2>Cashflow trend</h2>
              <p>Income vs expenses over time.</p>
            </div>
            <div className="dash-legend">
              <span className="is-income">Income</span>
              <span className="is-expense">Expense</span>
            </div>
          </div>
          {!mounted ? (
            <div className="dash-chart-loading">Loading chart…</div>
          ) : (
            <TrendChart data={trend} />
          )}
        </article>

        <article className="dash-panel dash-chart">
          <div className="dash-panel-head">
            <div>
              <h2>Period compare</h2>
              <p>Side-by-side bars for this range.</p>
            </div>
          </div>
          {!mounted ? (
            <div className="dash-chart-loading">Loading chart…</div>
          ) : (
            <CompareChart data={trend} />
          )}
        </article>

        <article className="dash-panel dash-chart">
          <div className="dash-panel-head">
            <div>
              <h2>Spend by category</h2>
              <p>Where money went this {period}.</p>
            </div>
          </div>
          {!mounted ? (
            <div className="dash-chart-loading">Loading chart…</div>
          ) : (
            <CategoryChart data={categories} />
          )}
        </article>

        <article className="dash-panel dash-chart">
          <div className="dash-panel-head">
            <div>
              <h2>Wallet mix</h2>
              <p>Share of balances across wallets.</p>
            </div>
            <Link href="/app/wallets">Manage</Link>
          </div>
          {!mounted ? (
            <div className="dash-chart-loading">Loading chart…</div>
          ) : (
            <WalletMixChart data={walletMix} />
          )}
        </article>
      </section>

      <section className="dash-panel dash-history fade-up fade-up-delay-4">
        <div className="dash-panel-head dash-history-head">
          <div>
            <h2>History</h2>
            <p>Recent activity for the selected period.</p>
          </div>
          <Link href="/app/transactions">Full ledger</Link>
        </div>

        {history.length === 0 ? (
          <p className="dash-empty px">No activity in this period yet.</p>
        ) : (
          <div className="dash-history-list">
            {history.map((group) => (
              <div key={group.dateLabel} className="dash-history-group">
                <p className="dash-history-date" suppressHydrationWarning>
                  {mounted ? group.dateLabel : "…"}
                </p>
                <div className="dash-history-items">
                  {group.items.map((tx) => (
                    <div key={tx.id} className="dash-tx">
                      <div className="dash-tx-main">
                        <p className="dash-tx-title">
                          {tx.merchant || tx.category?.name || tx.type}
                        </p>
                        <p className="dash-tx-sub">
                          <span suppressHydrationWarning>
                            {mounted
                              ? format(new Date(tx.occurredAt), "h:mm a")
                              : "--:--"}
                          </span>{" "}
                          · {tx.category?.name ?? "Uncategorized"} ·{" "}
                          {tx.wallet?.name ?? "No wallet"}
                          {tx.paymentMethod ? ` · ${tx.paymentMethod}` : ""}
                        </p>
                        {tx.description ? (
                          <p className="dash-tx-note">{tx.description}</p>
                        ) : null}
                      </div>
                      <div
                        className={`dash-tx-amt${
                          tx.type === "income" ? " is-up" : " is-down"
                        }`}
                      >
                        {tx.type === "income" ? "+" : "−"}
                        {mask(formatMoney(tx.amountMinor, tx.currency))}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  );
}
