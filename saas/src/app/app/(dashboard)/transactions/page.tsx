"use client";

import { FormEvent, useEffect, useMemo, useState } from "react";
import { format } from "date-fns";
import { groupHistory, type DashTx } from "@/lib/dashboard-stats";
import { AiAutofillHint } from "./AiAutofillHint";

type Wallet = { id: string; name: string };
type Category = { id: string; name: string; kind: string; colorHex?: string };

function money(minor: number, currency: string) {
  return new Intl.NumberFormat("en-AE", {
    style: "currency",
    currency,
  }).format(minor / 100);
}

async function uploadReceiptToImageKit(file: File): Promise<string> {
  const authRes = await fetch("/api/client/imagekit-auth");
  const auth = await authRes.json();
  if (!authRes.ok) {
    throw new Error(auth.error || "ImageKit auth failed");
  }

  const body = new FormData();
  body.append("file", file);
  body.append("fileName", `receipt_${Date.now()}_${file.name}`);
  body.append("publicKey", auth.publicKey);
  body.append("signature", auth.signature);
  body.append("expire", String(auth.expire));
  body.append("token", auth.token);
  body.append("folder", auth.folder || "fintrack/receipts");
  body.append("useUniqueFileName", "true");

  const upRes = await fetch("https://upload.imagekit.io/api/v1/files/upload", {
    method: "POST",
    body,
  });
  const upData = await upRes.json();
  if (!upRes.ok || !upData.url) {
    throw new Error(upData.message || "Receipt upload failed");
  }
  return upData.url as string;
}

export default function ClientTransactionsPage() {
  const [txs, setTxs] = useState<DashTx[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [query, setQuery] = useState("");
  const [typeFilter, setTypeFilter] = useState<"all" | "expense" | "income">("all");
  const [receiptFile, setReceiptFile] = useState<File | null>(null);
  const [receiptPreview, setReceiptPreview] = useState<string | null>(null);
  const [form, setForm] = useState({
    type: "expense",
    amount: "",
    merchant: "",
    walletId: "",
    categoryId: "",
    description: "",
    paymentMethod: "Card",
  });

  async function load() {
    const [txRes, wRes, cRes] = await Promise.all([
      fetch("/api/client/transactions"),
      fetch("/api/client/wallets"),
      fetch("/api/client/categories"),
    ]);
    const [txData, wData, cData] = await Promise.all([
      txRes.json(),
      wRes.json(),
      cRes.json(),
    ]);
    if (!txRes.ok) {
      setError(txData.error || "Failed to load");
      return;
    }
    setTxs(txData);
    setWallets(wData);
    setCategories(cData);
    if (!form.walletId && wData[0]) {
      setForm((f) => ({ ...f, walletId: wData[0].id }));
    }
  }

  useEffect(() => {
    void load();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const filteredCategories = categories.filter((c) => c.kind === form.type);

  const visible = useMemo(() => {
    return txs.filter((tx) => {
      if (typeFilter !== "all" && tx.type !== typeFilter) return false;
      if (!query.trim()) return true;
      const q = query.toLowerCase();
      return (
        (tx.merchant ?? "").toLowerCase().includes(q) ||
        (tx.description ?? "").toLowerCase().includes(q) ||
        (tx.category?.name ?? "").toLowerCase().includes(q) ||
        (tx.wallet?.name ?? "").toLowerCase().includes(q)
      );
    });
  }, [txs, query, typeFilter]);

  const grouped = useMemo(() => groupHistory(visible), [visible]);

  async function onCreate(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      let receiptUrl: string | undefined;
      if (receiptFile) {
        receiptUrl = await uploadReceiptToImageKit(receiptFile);
      }
      const res = await fetch("/api/client/transactions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          type: form.type,
          amount: Number(form.amount),
          merchant: form.merchant || undefined,
          description: form.description || undefined,
          paymentMethod: form.paymentMethod || undefined,
          receiptUrl,
          walletId: form.walletId || undefined,
          categoryId: form.categoryId || undefined,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Create failed");
      setForm((f) => ({
        ...f,
        amount: "",
        merchant: "",
        description: "",
      }));
      setReceiptFile(null);
      setReceiptPreview(null);
      await load();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Create failed");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="space-y-7">
      <div>
        <h1 className="display text-4xl">History</h1>
        <p className="text-[var(--muted)] mt-1">
          Track by date & time with merchant, category, wallet, and payment method.
        </p>
      </div>

      <form onSubmit={onCreate} className="card p-5 grid gap-4 md:grid-cols-3">
        <div className="md:col-span-3">
          <AiAutofillHint
            kind="product"
            preferredCurrency="AED"
            onResult={(data) => {
              setForm((f) => ({
                ...f,
                type: "expense",
                amount:
                  typeof data.amount === "number"
                    ? String(data.amount)
                    : f.amount,
                merchant:
                  typeof data.name === "string" && data.name
                    ? data.name
                    : f.merchant,
                description:
                  typeof data.description === "string" && data.description
                    ? data.description
                    : typeof data.notes === "string" && data.notes
                      ? data.notes
                      : f.description,
              }));
              if (typeof data.categoryHint === "string" && data.categoryHint) {
                const match = categories.find((c) =>
                  c.name
                    .toLowerCase()
                    .includes(String(data.categoryHint).toLowerCase()),
                );
                if (match) {
                  setForm((f) => ({ ...f, categoryId: match.id }));
                }
              }
            }}
          />
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Type</label>
          <select
            className="input"
            value={form.type}
            onChange={(e) =>
              setForm({ ...form, type: e.target.value, categoryId: "" })
            }
          >
            <option value="expense">Expense</option>
            <option value="income">Income</option>
          </select>
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Amount</label>
          <input
            className="input"
            type="number"
            min="0.01"
            step="0.01"
            value={form.amount}
            onChange={(e) => setForm({ ...form, amount: e.target.value })}
            required
          />
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Merchant / source</label>
          <input
            className="input"
            value={form.merchant}
            onChange={(e) => setForm({ ...form, merchant: e.target.value })}
            placeholder="Carrefour / Salary"
          />
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Wallet</label>
          <select
            className="input"
            value={form.walletId}
            onChange={(e) => setForm({ ...form, walletId: e.target.value })}
          >
            {wallets.map((w) => (
              <option key={w.id} value={w.id}>
                {w.name}
              </option>
            ))}
          </select>
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Category</label>
          <select
            className="input"
            value={form.categoryId}
            onChange={(e) => setForm({ ...form, categoryId: e.target.value })}
          >
            <option value="">Uncategorized</option>
            {filteredCategories.map((c) => (
              <option key={c.id} value={c.id}>
                {c.name}
              </option>
            ))}
          </select>
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Payment method</label>
          <select
            className="input"
            value={form.paymentMethod}
            onChange={(e) => setForm({ ...form, paymentMethod: e.target.value })}
          >
            <option>Card</option>
            <option>Cash</option>
            <option>Bank transfer</option>
            <option>Apple Pay</option>
          </select>
        </div>
        <div className="md:col-span-2">
          <label className="block text-sm font-bold mb-1">Note</label>
          <input
            className="input"
            value={form.description}
            onChange={(e) => setForm({ ...form, description: e.target.value })}
          />
        </div>
        <div>
          <label className="block text-sm font-bold mb-1">Invoice / receipt</label>
          <input
            className="input"
            type="file"
            accept="image/*,application/pdf"
            onChange={(e) => {
              const file = e.target.files?.[0] ?? null;
              setReceiptFile(file);
              setReceiptPreview(file ? URL.createObjectURL(file) : null);
            }}
          />
          {receiptPreview && (
            // eslint-disable-next-line @next/next/no-img-element
            <img
              src={receiptPreview}
              alt="Receipt preview"
              className="mt-2 h-20 w-auto rounded-xl border border-[var(--line)] object-cover"
            />
          )}
        </div>
        <div className="flex items-end">
          <button className="btn btn-primary w-full" disabled={saving}>
            {saving ? "Saving…" : "Add transaction"}
          </button>
        </div>
      </form>

      <div className="flex flex-wrap gap-3">
        <input
          className="input max-w-sm"
          placeholder="Search merchant, category, wallet…"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
        />
        <div className="inline-flex p-1 rounded-2xl bg-white border border-[var(--line)]">
          {(["all", "expense", "income"] as const).map((t) => (
            <button
              key={t}
              type="button"
              onClick={() => setTypeFilter(t)}
              className={`px-3 py-1.5 rounded-xl text-sm font-bold capitalize ${
                typeFilter === t
                  ? "bg-[var(--brand)] text-white"
                  : "text-[var(--muted)]"
              }`}
            >
              {t}
            </button>
          ))}
        </div>
      </div>

      {error && <p className="text-sm font-bold text-[var(--warn)]">{error}</p>}

      <section className="panel overflow-hidden">
        {grouped.length === 0 ? (
          <p className="px-5 py-10 text-[var(--muted)]">No transactions found.</p>
        ) : (
          <div className="divide-y divide-[var(--line)]">
            {grouped.map((group) => (
              <div key={group.dateLabel} className="px-5 py-4">
                <p className="text-xs font-extrabold uppercase tracking-[0.14em] text-[var(--muted)] mb-3">
                  {group.dateLabel}
                </p>
                <div className="space-y-3">
                  {group.items.map((tx) => (
                    <div
                      key={tx.id}
                      className="flex items-start justify-between gap-3 rounded-2xl px-3 py-3 bg-[rgba(15,159,134,0.04)]"
                    >
                      <div className="min-w-0">
                        <p className="font-bold">
                          {tx.merchant || tx.category?.name || tx.type}
                        </p>
                        <p className="text-sm text-[var(--muted)]">
                          {format(new Date(tx.occurredAt), "h:mm a")} ·{" "}
                          {tx.category?.name ?? "Uncategorized"} ·{" "}
                          {tx.wallet?.name ?? "No wallet"}
                          {tx.paymentMethod ? ` · ${tx.paymentMethod}` : ""}
                        </p>
                        {tx.description && (
                          <p className="text-sm text-[var(--muted)] mt-0.5">
                            {tx.description}
                          </p>
                        )}
                        {tx.receiptUrl && (
                          <a
                            href={tx.receiptUrl}
                            target="_blank"
                            rel="noreferrer"
                            className="inline-flex items-center gap-1 mt-1 text-sm font-bold text-[var(--brand)]"
                          >
                            View receipt
                          </a>
                        )}
                      </div>
                      {tx.receiptUrl && (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img
                          src={tx.receiptUrl}
                          alt=""
                          className="h-12 w-12 rounded-xl object-cover border border-[var(--line)] shrink-0"
                        />
                      )}
                      <div
                        className="font-extrabold whitespace-nowrap"
                        style={{
                          color:
                            tx.type === "income"
                              ? "var(--brand-deep)"
                              : "var(--warn)",
                        }}
                      >
                        {tx.type === "income" ? "+" : "−"}
                        {money(tx.amountMinor, tx.currency)}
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
