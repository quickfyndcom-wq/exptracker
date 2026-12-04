"use client";

import { FormEvent, useEffect, useMemo, useState } from "react";
import {
  Field,
  FormCard,
  ModuleScaffold,
  money,
} from "@/components/client/ModuleScaffold";

type Wallet = {
  id: string;
  name: string;
  currency: string;
  balanceMinor: number;
  bankName?: string | null;
};
type Recipient = { id: string; name: string; receiveCurrency: string };
type Remittance = {
  id: string;
  sendMinor: number;
  sendCurrency: string;
  receiveMinor: number;
  receiveCurrency: string;
  feeMinor: number;
  recipient?: Recipient | null;
  wallet?: { name: string; currency: string } | null;
  occurredAt: string;
};

export default function RemittancesPage() {
  const [rows, setRows] = useState<Remittance[]>([]);
  const [recipients, setRecipients] = useState<Recipient[]>([]);
  const [wallets, setWallets] = useState<Wallet[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [recipientForm, setRecipientForm] = useState({
    name: "",
    receiveCurrency: "INR",
  });
  const [form, setForm] = useState({
    recipientId: "",
    walletId: "",
    sendCurrency: "AED",
    send: 0,
    receive: 0,
    fee: 0,
    rate: "22.70",
    provider: "",
  });

  const filteredWallets = useMemo(
    () =>
      wallets.filter(
        (w) => w.currency.toUpperCase() === form.sendCurrency.toUpperCase(),
      ),
    [wallets, form.sendCurrency],
  );

  const selectedWallet = filteredWallets.find((w) => w.id === form.walletId);

  async function load() {
    const [rRes, pRes, wRes] = await Promise.all([
      fetch("/api/client/remittances"),
      fetch("/api/client/remittance-recipients"),
      fetch("/api/client/wallets"),
    ]);
    const rData = await rRes.json();
    const pData = await pRes.json();
    const wData = await wRes.json();
    if (!rRes.ok) setError(rData.error || "Failed");
    else setRows(rData);
    if (pRes.ok) setRecipients(pData);
    if (wRes.ok) setWallets(wData);
  }

  useEffect(() => {
    void load();
  }, []);

  function setSendCurrency(ccy: "AED" | "INR") {
    setForm((prev) => {
      const nextWallets = wallets.filter(
        (w) => w.currency.toUpperCase() === ccy,
      );
      return {
        ...prev,
        sendCurrency: ccy,
        walletId: nextWallets[0]?.id || "",
        rate: ccy === "INR" ? "1" : prev.rate === "1" ? "22.70" : prev.rate,
        receive:
          ccy === "INR"
            ? prev.send
            : Number((prev.send * Number(prev.rate || 0)).toFixed(2)),
      };
    });
    setError(null);
  }

  function updateSend(amount: number) {
    setForm((prev) => ({
      ...prev,
      send: amount,
      receive:
        prev.sendCurrency === "INR"
          ? amount
          : Number((amount * Number(prev.rate || 0)).toFixed(2)),
    }));
  }

  function updateRate(rate: string) {
    setForm((prev) => ({
      ...prev,
      rate,
      receive:
        prev.sendCurrency === "INR"
          ? prev.send
          : Number((prev.send * Number(rate || 0)).toFixed(2)),
    }));
  }

  async function addRecipient(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    const res = await fetch("/api/client/remittance-recipients", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(recipientForm),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setRecipientForm({ name: "", receiveCurrency: "INR" });
    await load();
  }

  async function addRemit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    if (!form.walletId) {
      setError(`Choose a ${form.sendCurrency} bank / wallet to deduct from`);
      return;
    }
    setSaving(true);
    const res = await fetch("/api/client/remittances", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        recipientId: form.recipientId || undefined,
        walletId: form.walletId,
        send: form.send,
        sendCurrency: form.sendCurrency,
        receive: form.receive,
        receiveCurrency: "INR",
        fee: form.fee,
        rate: form.sendCurrency === "INR" ? "1" : form.rate,
        provider: form.provider || undefined,
      }),
    });
    const data = await res.json();
    setSaving(false);
    if (!res.ok) {
      setError(data.error || "Failed");
      return;
    }
    setForm((prev) => ({
      ...prev,
      recipientId: "",
      send: 0,
      receive: 0,
      fee: 0,
      provider: "",
    }));
    await load();
  }

  return (
    <ModuleScaffold
      title="Family support"
      subtitle="Choose AED or INR, pick the bank, amount is auto-deducted"
    >
      {error ? (
        <p className="mb-3 rounded-lg border border-rose-200 bg-rose-50 px-3 py-2 text-sm text-rose-800">
          {error}
        </p>
      ) : null}
      <div className="grid lg:grid-cols-2 gap-5">
        <div className="space-y-5">
          <FormCard
            title="Add recipient"
            onSubmit={addRecipient}
            saving={saving}
          >
            <Field label="Name">
              <input
                className="input"
                value={recipientForm.name}
                onChange={(e) =>
                  setRecipientForm({ ...recipientForm, name: e.target.value })
                }
                required
              />
            </Field>
            <Field label="Receive currency">
              <select
                className="input"
                value={recipientForm.receiveCurrency}
                onChange={(e) =>
                  setRecipientForm({
                    ...recipientForm,
                    receiveCurrency: e.target.value,
                  })
                }
              >
                <option value="INR">INR</option>
                <option value="AED">AED</option>
              </select>
            </Field>
          </FormCard>

          <FormCard
            title="Send family support"
            onSubmit={addRemit}
            saving={saving}
            submitLabel={`Send & deduct ${form.sendCurrency}`}
          >
            <Field label="Recipient">
              <select
                className="input"
                value={form.recipientId}
                onChange={(e) =>
                  setForm({ ...form, recipientId: e.target.value })
                }
                required
              >
                <option value="">Select</option>
                {recipients.map((r) => (
                  <option key={r.id} value={r.id}>
                    {r.name}
                  </option>
                ))}
              </select>
            </Field>

            <Field label="Send currency">
              <div className="grid grid-cols-2 gap-2">
                {(["AED", "INR"] as const).map((ccy) => (
                  <button
                    key={ccy}
                    type="button"
                    className={`rounded-lg border px-3 py-2.5 text-sm font-bold ${
                      form.sendCurrency === ccy
                        ? "border-teal-600 bg-teal-50 text-teal-900"
                        : "border-[var(--line)] bg-white"
                    }`}
                    onClick={() => setSendCurrency(ccy)}
                  >
                    {ccy}
                  </button>
                ))}
              </div>
            </Field>

            <Field
              label={`From bank / wallet (${form.sendCurrency})`}
            >
              <select
                className="input"
                value={form.walletId}
                onChange={(e) =>
                  setForm({ ...form, walletId: e.target.value })
                }
                required
              >
                <option value="">
                  {filteredWallets.length
                    ? "Select wallet"
                    : `No ${form.sendCurrency} wallets — add one first`}
                </option>
                {filteredWallets.map((w) => (
                  <option key={w.id} value={w.id}>
                    {w.name}
                    {w.bankName ? ` · ${w.bankName}` : ""} ·{" "}
                    {money(w.balanceMinor, w.currency)}
                  </option>
                ))}
              </select>
              {selectedWallet ? (
                <p className="mt-1 text-xs text-[var(--muted)]">
                  Available {money(selectedWallet.balanceMinor, selectedWallet.currency)} — this
                  amount will be deducted on save
                </p>
              ) : null}
            </Field>

            <Field label={`Amount (${form.sendCurrency})`}>
              <input
                className="input"
                type="number"
                step="0.01"
                min="0.01"
                value={form.send || ""}
                onChange={(e) => updateSend(Number(e.target.value))}
                required
              />
            </Field>
            <Field label={`Fee (${form.sendCurrency})`}>
              <input
                className="input"
                type="number"
                step="0.01"
                min="0"
                value={form.fee || ""}
                onChange={(e) =>
                  setForm({ ...form, fee: Number(e.target.value) })
                }
              />
            </Field>

            {form.sendCurrency === "AED" ? (
              <>
                <Field label="FX rate (AED → INR)">
                  <input
                    className="input"
                    value={form.rate}
                    onChange={(e) => updateRate(e.target.value)}
                    placeholder="22.70"
                  />
                </Field>
                <Field label="Family receives (INR)">
                  <input
                    className="input"
                    type="number"
                    step="0.01"
                    value={form.receive || ""}
                    onChange={(e) =>
                      setForm({ ...form, receive: Number(e.target.value) })
                    }
                  />
                </Field>
              </>
            ) : (
              <p className="text-xs text-[var(--muted)]">
                Sending INR — same amount is recorded as received (no FX).
              </p>
            )}
          </FormCard>
        </div>

        <div className="space-y-3">
          {rows.map((r) => (
            <div key={r.id} className="panel p-5 flex justify-between gap-3">
              <div>
                <div className="font-semibold">
                  {r.recipient?.name || "Family support"}
                </div>
                <div className="text-xs text-[var(--muted)]">
                  {new Date(r.occurredAt).toLocaleDateString()}
                  {r.wallet ? ` · from ${r.wallet.name}` : ""}
                </div>
              </div>
              <div className="text-right">
                <div className="font-bold">
                  −{money(r.sendMinor + r.feeMinor, r.sendCurrency)}
                </div>
                <div className="text-xs text-[var(--muted)]">
                  {money(r.receiveMinor, r.receiveCurrency)} received
                </div>
              </div>
            </div>
          ))}
          {rows.length === 0 ? (
            <p className="panel p-5 text-sm text-[var(--muted)]">
              No family support transfers yet.
            </p>
          ) : null}
        </div>
      </div>
    </ModuleScaffold>
  );
}
