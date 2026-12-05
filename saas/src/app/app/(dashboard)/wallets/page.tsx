"use client";

import { FormEvent, useEffect, useMemo, useState } from "react";
import { SUPPORTED_CURRENCIES } from "@/lib/currencies";

type Wallet = {
  id: string;
  name: string;
  type: string;
  bankName: string | null;
  nickname: string | null;
  lastFour: string | null;
  countryCode: string;
  currency: string;
  openingBalanceMinor: number;
  openingBalanceDate: string;
  balanceMinor: number;
  colorHex: string;
  notes: string | null;
  includeInTotal: boolean;
};

const ACCOUNT_TYPES = [
  { value: "current", label: "Current" },
  { value: "savings", label: "Savings" },
  { value: "salary", label: "Salary" },
  { value: "cash", label: "Cash" },
  { value: "creditCard", label: "Credit card" },
  { value: "fixedDeposit", label: "Fixed deposit" },
  { value: "digitalWallet", label: "Digital wallet" },
];

const COUNTRIES: Record<string, string> = {
  AE: "United Arab Emirates",
  IN: "India",
  SA: "Saudi Arabia",
  US: "United States",
  GB: "United Kingdom",
};

function money(minor: number, currency: string) {
  return new Intl.NumberFormat("en-AE", {
    style: "currency",
    currency,
  }).format(minor / 100);
}

function typeLabel(type: string) {
  return ACCOUNT_TYPES.find((t) => t.value === type)?.label ?? type;
}

function needsBank(type: string) {
  return ["current", "savings", "salary", "creditCard", "fixedDeposit", "digitalWallet"].includes(
    type,
  );
}

export default function ClientWalletsPage() {
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [cashSaving, setCashSaving] = useState(false);
  const [hide, setHide] = useState(false);
  const [showMore, setShowMore] = useState(false);
  const [expanded, setExpanded] = useState<string | null>(null);
  const [cashAction, setCashAction] = useState<"withdraw" | "add">("withdraw");
  const [cashAmount, setCashAmount] = useState(0);
  const [cashNote, setCashNote] = useState("");
  const [cashWalletId, setCashWalletId] = useState("");
  const [bankWalletId, setBankWalletId] = useState("");
  const [form, setForm] = useState({
    name: "",
    nickname: "",
    bankName: "",
    lastFour: "",
    type: "current",
    countryCode: "AE",
    currency: "AED",
    balance: 0,
    notes: "",
    includeInTotal: true,
  });

  const cashWallets = useMemo(
    () => wallets.filter((w) => w.type === "cash"),
    [wallets],
  );
  const bankWallets = useMemo(
    () =>
      wallets.filter((w) =>
        ["current", "savings", "salary", "digitalWallet", "fixedDeposit"].includes(
          w.type,
        ),
      ),
    [wallets],
  );

  async function load() {
    const res = await fetch("/api/client/wallets");
    const data = await res.json();
    if (!res.ok) {
      setError(data.error || "Failed to load");
      return;
    }
    setWallets(data);
  }

  useEffect(() => {
    void load();
  }, []);

  const combined = useMemo(() => {
    return wallets
      .filter((w) => w.includeInTotal && w.type !== "creditCard")
      .reduce((sum, w) => sum + w.balanceMinor, 0);
  }, [wallets]);

  const byCountry = useMemo(() => {
    const map = new Map<string, Wallet[]>();
    for (const w of wallets) {
      const list = map.get(w.countryCode) ?? [];
      list.push(w);
      map.set(w.countryCode, list);
    }
    return [...map.entries()];
  }, [wallets]);

  async function onCreate(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const res = await fetch("/api/client/wallets", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: form.name || form.nickname || typeLabel(form.type),
          nickname: form.nickname || undefined,
          bankName: form.bankName || undefined,
          lastFour: form.lastFour || undefined,
          type: form.type,
          countryCode: form.countryCode,
          currency: form.currency,
          balance: Number(form.balance),
          notes: form.notes || undefined,
          includeInTotal: form.includeInTotal,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Create failed");
      setForm({
        name: "",
        nickname: "",
        bankName: "",
        lastFour: "",
        type: "current",
        countryCode: "AE",
        currency: "AED",
        balance: 0,
        notes: "",
        includeInTotal: true,
      });
      setShowMore(false);
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Create failed");
    } finally {
      setSaving(false);
    }
  }

  async function toggleOverview(id: string, includeInTotal: boolean) {
    await fetch(`/api/client/wallets/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ includeInTotal: !includeInTotal }),
    });
    await load();
  }

  async function archiveWallet(id: string) {
    if (!confirm("Archive this wallet?")) return;
    await fetch(`/api/client/wallets/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ isActive: false }),
    });
    await load();
  }

  async function onCash(e: FormEvent) {
    e.preventDefault();
    setCashSaving(true);
    setError(null);
    try {
      const bank =
        bankWallets.find((w) => w.id === bankWalletId) ?? bankWallets[0];
      const cash =
        cashWallets.find((w) => w.id === cashWalletId) ?? cashWallets[0];
      const res = await fetch("/api/client/wallets/cash", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: cashAction,
          amount: Number(cashAmount),
          bankWalletId:
            cashAction === "withdraw" ? bank?.id ?? bankWalletId : undefined,
          cashWalletId: cash?.id || cashWalletId || undefined,
          currency:
            cashAction === "withdraw"
              ? bank?.currency
              : cash?.currency || form.currency,
          description: cashNote || undefined,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Cash action failed");
      setCashAmount(0);
      setCashNote("");
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Cash action failed");
    } finally {
      setCashSaving(false);
    }
  }

  const mask = (value: string) => (hide ? "••••••" : value);

  return (
    <div className="space-y-7">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="display text-4xl">Wallets</h1>
          <p className="text-[var(--muted)] mt-1">
            Same account details as the app — banks, cash & cards.
          </p>
        </div>
        <button className="btn btn-ghost" onClick={() => setHide((v) => !v)}>
          {hide ? "Show balances" : "Hide balances"}
        </button>
      </div>

      <section className="hero-band p-6 md:p-8">
        <div className="relative flex flex-col md:flex-row md:items-end md:justify-between gap-4">
          <div>
            <p className="text-xs font-extrabold uppercase tracking-[0.18em] text-[rgba(215,235,230,0.55)]">
              Combined balance
            </p>
            <p className="display text-5xl mt-2 text-white">
              {mask(money(combined, "AED"))}
            </p>
            <p className="text-sm text-[rgba(215,235,230,0.7)] mt-2">
              {wallets.length} wallets · excluding credit cards
            </p>
          </div>
        </div>
      </section>

      <form onSubmit={onCash} className="card p-5 space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="display text-2xl">Cash</h2>
            <p className="text-sm text-[var(--muted)] mt-1">
              Withdraw from a bank (auto-deduct) or add physical cash.
            </p>
          </div>
          <div className="flex gap-2">
            <button
              type="button"
              className={`btn ${cashAction === "withdraw" ? "btn-primary" : "btn-ghost"}`}
              onClick={() => setCashAction("withdraw")}
            >
              Withdraw
            </button>
            <button
              type="button"
              className={`btn ${cashAction === "add" ? "btn-primary" : "btn-ghost"}`}
              onClick={() => setCashAction("add")}
            >
              Add cash
            </button>
          </div>
        </div>
        <div className="grid gap-4 md:grid-cols-3">
          {cashAction === "withdraw" && (
            <div>
              <label className="block text-sm font-bold mb-1">From bank</label>
              <select
                className="input"
                value={bankWalletId || bankWallets[0]?.id || ""}
                onChange={(e) => setBankWalletId(e.target.value)}
                required
              >
                {bankWallets.length === 0 && (
                  <option value="">Add a bank wallet first</option>
                )}
                {bankWallets.map((w) => (
                  <option key={w.id} value={w.id}>
                    {(w.bankName || w.name) +
                      ` · ${money(w.balanceMinor, w.currency)}`}
                  </option>
                ))}
              </select>
            </div>
          )}
          <div>
            <label className="block text-sm font-bold mb-1">Cash wallet</label>
            <select
              className="input"
              value={cashWalletId || cashWallets[0]?.id || ""}
              onChange={(e) => setCashWalletId(e.target.value)}
            >
              {cashWallets.length === 0 && (
                <option value="">Auto-create Cash</option>
              )}
              {cashWallets.map((w) => (
                <option key={w.id} value={w.id}>
                  {w.name} · {money(w.balanceMinor, w.currency)}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">Amount</label>
            <input
              className="input"
              type="number"
              min="0.01"
              step="0.01"
              value={cashAmount || ""}
              onChange={(e) => setCashAmount(Number(e.target.value))}
              required
            />
          </div>
          <div className="md:col-span-3">
            <label className="block text-sm font-bold mb-1">Note</label>
            <input
              className="input"
              value={cashNote}
              onChange={(e) => setCashNote(e.target.value)}
              placeholder={
                cashAction === "withdraw" ? "ATM · Mall" : "Starting cash"
              }
            />
          </div>
        </div>
        <button
          className="btn btn-primary"
          disabled={
            cashSaving || (cashAction === "withdraw" && bankWallets.length === 0)
          }
        >
          {cashSaving
            ? "Saving…"
            : cashAction === "withdraw"
              ? "Withdraw to cash"
              : "Add cash"}
        </button>
      </form>

      <form onSubmit={onCreate} className="card p-5 space-y-4">
        <div className="flex items-center justify-between gap-3">
          <h2 className="display text-2xl">Add wallet</h2>
          <button
            type="button"
            className="text-sm font-bold text-[var(--brand-deep)]"
            onClick={() => setShowMore((v) => !v)}
          >
            {showMore ? "Fewer fields" : "More details"}
          </button>
        </div>

        <div className="grid gap-4 md:grid-cols-3">
          <div>
            <label className="block text-sm font-bold mb-1">Type</label>
            <select
              className="input"
              value={form.type}
              onChange={(e) => setForm({ ...form, type: e.target.value })}
            >
              {ACCOUNT_TYPES.map((t) => (
                <option key={t.value} value={t.value}>
                  {t.label}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">Display name</label>
            <input
              className="input"
              value={form.name}
              onChange={(e) => setForm({ ...form, name: e.target.value })}
              placeholder="ENBD Current"
            />
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">Nickname</label>
            <input
              className="input"
              value={form.nickname}
              onChange={(e) => setForm({ ...form, nickname: e.target.value })}
              placeholder="Salary account"
            />
          </div>
          {needsBank(form.type) && (
            <div>
              <label className="block text-sm font-bold mb-1">
                Bank / provider
              </label>
              <input
                className="input"
                value={form.bankName}
                onChange={(e) => setForm({ ...form, bankName: e.target.value })}
                required
                placeholder="Emirates NBD"
              />
            </div>
          )}
          <div>
            <label className="block text-sm font-bold mb-1">Opening balance</label>
            <input
              className="input"
              type="number"
              step="0.01"
              value={form.balance}
              onChange={(e) =>
                setForm({ ...form, balance: Number(e.target.value) })
              }
            />
          </div>
          <div>
            <label className="block text-sm font-bold mb-1">Currency</label>
            <select
              className="input"
              value={form.currency}
              onChange={(e) => setForm({ ...form, currency: e.target.value })}
            >
              {SUPPORTED_CURRENCIES.map((c) => (
                <option key={c.code} value={c.code}>
                  {c.label}
                </option>
              ))}
            </select>
          </div>
        </div>

        {showMore && (
          <div className="grid gap-4 md:grid-cols-3 pt-2 border-t border-[var(--line)]">
            <div>
              <label className="block text-sm font-bold mb-1">Last 4 digits</label>
              <input
                className="input"
                maxLength={4}
                value={form.lastFour}
                onChange={(e) =>
                  setForm({
                    ...form,
                    lastFour: e.target.value.replace(/\D/g, "").slice(0, 4),
                  })
                }
                placeholder="1234"
              />
            </div>
            <div>
              <label className="block text-sm font-bold mb-1">Country</label>
              <select
                className="input"
                value={form.countryCode}
                onChange={(e) =>
                  setForm({ ...form, countryCode: e.target.value })
                }
              >
                {Object.entries(COUNTRIES).map(([code, label]) => (
                  <option key={code} value={code}>
                    {label}
                  </option>
                ))}
              </select>
            </div>
            <div className="md:col-span-3">
              <label className="block text-sm font-bold mb-1">Notes</label>
              <input
                className="input"
                value={form.notes}
                onChange={(e) => setForm({ ...form, notes: e.target.value })}
                placeholder="Optional notes"
              />
            </div>
            <label className="flex items-center gap-2 text-sm font-semibold md:col-span-3">
              <input
                type="checkbox"
                checked={form.includeInTotal}
                onChange={(e) =>
                  setForm({ ...form, includeInTotal: e.target.checked })
                }
              />
              Include in net worth / overview
            </label>
          </div>
        )}

        <button className="btn btn-primary" disabled={saving}>
          {saving ? "Saving…" : "Add wallet"}
        </button>
      </form>

      {error && <p className="text-sm font-bold text-[var(--warn)]">{error}</p>}

      {byCountry.map(([country, list]) => (
        <section key={country} className="space-y-3">
          <h2 className="text-xs font-extrabold uppercase tracking-[0.16em] text-[var(--brand-deep)]">
            {COUNTRIES[country] ?? country}
          </h2>
          {list.map((w) => {
            const open = expanded === w.id;
            return (
              <article key={w.id} className="panel overflow-hidden">
                <button
                  type="button"
                  className="w-full text-left px-5 py-4 flex items-center justify-between gap-3"
                  onClick={() => setExpanded(open ? null : w.id)}
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <span
                      className="h-11 w-11 rounded-2xl shrink-0"
                      style={{ background: w.colorHex }}
                    />
                    <div className="min-w-0">
                      <p className="font-extrabold truncate">
                        {w.nickname || w.name}
                      </p>
                      <p className="text-sm text-[var(--muted)] truncate">
                        {typeLabel(w.type)}
                        {w.bankName ? ` · ${w.bankName}` : ""}
                        {w.lastFour ? ` · ••${w.lastFour}` : ""}
                      </p>
                    </div>
                  </div>
                  <div className="text-right">
                    <p className="display text-2xl">
                      {mask(money(w.balanceMinor, w.currency))}
                    </p>
                    <p className="text-xs text-[var(--muted)]">
                      {w.includeInTotal ? "In overview" : "Hidden from overview"}
                    </p>
                  </div>
                </button>

                {open && (
                  <div className="px-5 pb-5 border-t border-[var(--line)] pt-4 grid gap-3 md:grid-cols-2 text-sm">
                    <Detail label="Account name" value={w.name} />
                    <Detail label="Nickname" value={w.nickname || "—"} />
                    <Detail label="Type" value={typeLabel(w.type)} />
                    <Detail label="Bank / provider" value={w.bankName || "—"} />
                    <Detail
                      label="Last 4"
                      value={w.lastFour ? `•••• ${w.lastFour}` : "—"}
                    />
                    <Detail
                      label="Country"
                      value={COUNTRIES[w.countryCode] ?? w.countryCode}
                    />
                    <Detail label="Currency" value={w.currency} />
                    <Detail
                      label="Opening balance"
                      value={money(w.openingBalanceMinor, w.currency)}
                    />
                    <Detail
                      label="Opened on"
                      value={new Date(w.openingBalanceDate).toLocaleDateString()}
                    />
                    <Detail label="Notes" value={w.notes || "—"} />
                    <div className="md:col-span-2 flex flex-wrap gap-2 pt-2">
                      <button
                        className="btn btn-ghost"
                        onClick={() => toggleOverview(w.id, w.includeInTotal)}
                      >
                        {w.includeInTotal
                          ? "Hide from overview"
                          : "Show in overview"}
                      </button>
                      <button
                        className="btn btn-ghost"
                        style={{ color: "var(--warn)" }}
                        onClick={() => archiveWallet(w.id)}
                      >
                        Archive
                      </button>
                    </div>
                  </div>
                )}
              </article>
            );
          })}
        </section>
      ))}

      {wallets.length === 0 && (
        <p className="text-[var(--muted)]">No wallets yet — add your first bank or cash account.</p>
      )}
    </div>
  );
}

function Detail({ label, value }: { label: string; value: string }) {
  return (
    <div>
      <p className="text-xs font-extrabold uppercase tracking-[0.12em] text-[var(--muted)]">
        {label}
      </p>
      <p className="font-semibold mt-1">{value}</p>
    </div>
  );
}
