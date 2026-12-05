"use client";

import { useEffect, useState } from "react";
import { useParams } from "next/navigation";

type Member = {
  id: string;
  displayName: string;
  shareMinor: number;
  paidMinor: number;
  role: string;
  status: string;
  remainingMinor: number;
};

type Split = {
  title: string;
  totalMinor: number;
  currency: string;
  status: string;
  createdByName: string;
  notes: string | null;
  inviteCode: string;
  members: Member[];
};

function money(minor: number, currency: string) {
  return new Intl.NumberFormat("en-AE", {
    style: "currency",
    currency,
  }).format(minor / 100);
}

export default function PublicSplitPage() {
  const params = useParams<{ code: string }>();
  const code = params.code;
  const [split, setSplit] = useState<Split | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [picked, setPicked] = useState<string>("");

  async function load() {
    const res = await fetch(`/api/public/splits/${code}`);
    const data = await res.json();
    if (!res.ok) {
      setError(data.error || "Split not found");
      return;
    }
    setSplit(data);
    const firstOwing = (data.members as Member[]).find(
      (m) => m.status !== "settled" && m.role !== "payer",
    );
    setPicked(firstOwing?.id || data.members[0]?.id || "");
  }

  useEffect(() => {
    void load();
  }, [code]);

  async function settle() {
    if (!picked) return;
    setBusy(true);
    setError(null);
    const res = await fetch(`/api/public/splits/${code}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ memberId: picked, method: "mark" }),
    });
    const data = await res.json();
    setBusy(false);
    if (!res.ok) {
      setError(data.error || "Could not settle");
      return;
    }
    await load();
  }

  if (!split && !error) {
    return (
      <main className="min-h-screen grid place-items-center p-6 bg-[var(--bg,#F3F0F8)]">
        <p className="text-[var(--muted)]">Loading split…</p>
      </main>
    );
  }

  if (error && !split) {
    return (
      <main className="min-h-screen grid place-items-center p-6">
        <p className="font-bold text-[var(--warn)]">{error}</p>
      </main>
    );
  }

  if (!split) return null;

  return (
    <main className="min-h-screen bg-[linear-gradient(160deg,#F3F0F8,#E8F6F1)] px-4 py-10">
      <div className="mx-auto max-w-lg space-y-5">
        <div className="text-center">
          <p className="text-xs font-extrabold uppercase tracking-[0.18em] text-[#7C6CF0]">
            FinTrack Split
          </p>
          <h1 className="display text-4xl mt-2">{split.title}</h1>
          <p className="text-[var(--muted)] mt-2">
            {split.createdByName} invited you ·{" "}
            {money(split.totalMinor, split.currency)} total · {split.status}
          </p>
        </div>

        <section className="rounded-3xl bg-white p-5 shadow-sm border border-[#E8E2F2] space-y-3">
          {split.members.map((m) => (
            <div
              key={m.id}
              className={`flex items-center justify-between gap-3 rounded-2xl px-3 py-3 ${
                picked === m.id ? "bg-[#F3F0F8]" : ""
              }`}
            >
              <button
                type="button"
                className="text-left min-w-0 flex-1"
                onClick={() => setPicked(m.id)}
              >
                <p className="font-extrabold truncate">{m.displayName}</p>
                <p className="text-xs text-[var(--muted)]">
                  {m.role === "payer" ? "Paid the bill" : m.status} · share{" "}
                  {money(m.shareMinor, split.currency)}
                </p>
              </button>
              <div className="text-right shrink-0">
                <p className="font-bold">
                  {m.remainingMinor > 0
                    ? money(m.remainingMinor, split.currency)
                    : "Settled"}
                </p>
              </div>
            </div>
          ))}
        </section>

        {error ? (
          <p className="text-sm font-bold text-[var(--warn)]">{error}</p>
        ) : null}

        <div className="flex flex-col gap-3">
          <button
            type="button"
            className="btn btn-primary w-full"
            disabled={busy || split.status === "settled"}
            onClick={() => void settle()}
          >
            {busy ? "Saving…" : "Mark my share as paid"}
          </button>
          <a
            className="btn btn-ghost w-full text-center"
            href="/downloads/fintrack.apk"
          >
            Download FinTrack app
          </a>
          <a className="text-center text-sm font-bold text-[#7C6CF0]" href="/">
            Learn more at fintrack.site
          </a>
        </div>

        {split.notes ? (
          <p className="text-sm text-[var(--muted)] text-center">{split.notes}</p>
        ) : null}
      </div>
    </main>
  );
}
