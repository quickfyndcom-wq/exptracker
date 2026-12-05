"use client";

import { useState } from "react";

/** Lightweight AI prompt box for expense/product autofill on web forms. */
export function AiAutofillHint({
  kind = "product",
  preferredCurrency = "AED",
  onResult,
}: {
  kind?: "transaction" | "loan" | "bill" | "product";
  preferredCurrency?: string;
  onResult: (data: Record<string, unknown>) => void;
}) {
  const [prompt, setPrompt] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function run() {
    if (prompt.trim().length < 3) return;
    setBusy(true);
    setError(null);
    try {
      const res = await fetch("/api/client/ai/autofill", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          kind,
          prompt: prompt.trim(),
          preferredCurrency,
        }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "AI failed");
      onResult(data);
    } catch (e) {
      setError(e instanceof Error ? e.message : "AI failed");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="rounded-xl border border-[var(--line)] bg-[#f7faf9] p-3 space-y-2">
      <p className="text-sm font-semibold">AI autofill</p>
      <div className="flex gap-2">
        <input
          className="input flex-1"
          placeholder="e.g. iPhone 16 Pro 4299 AED from Apple Store"
          value={prompt}
          onChange={(e) => setPrompt(e.target.value)}
        />
        <button
          type="button"
          className="btn btn-secondary"
          disabled={busy}
          onClick={() => void run()}
        >
          {busy ? "…" : "Fill"}
        </button>
      </div>
      {error ? <p className="text-xs text-[var(--warn)]">{error}</p> : null}
    </div>
  );
}
