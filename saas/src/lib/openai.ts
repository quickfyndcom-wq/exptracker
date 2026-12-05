export function openAiConfigured() {
  return Boolean(process.env.OPENAI_API_KEY?.trim());
}

function baseUrl() {
  return (
    process.env.OPENAI_BASE_URL?.trim().replace(/\/$/, "") ||
    "https://api.openai.com/v1"
  );
}

function defaultModel() {
  return process.env.OPENAI_MODEL?.trim() || "gpt-4.1-mini";
}

function autofillModel() {
  return (
    process.env.OPENAI_PRODUCT_AUTOFILL_MODEL?.trim() ||
    process.env.OPENAI_MODEL?.trim() ||
    "gpt-4.1-mini"
  );
}

type ChatMessage = { role: "system" | "user" | "assistant"; content: string };

export async function openAiChatJson<T>(input: {
  messages: ChatMessage[];
  model?: string;
  temperature?: number;
}): Promise<T> {
  const key = process.env.OPENAI_API_KEY?.trim();
  if (!key) throw new Error("OPENAI_NOT_CONFIGURED");

  const res = await fetch(`${baseUrl()}/chat/completions`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${key}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model: input.model || defaultModel(),
      temperature: input.temperature ?? 0.3,
      response_format: { type: "json_object" },
      messages: input.messages,
    }),
  });

  const data = (await res.json()) as {
    error?: { message?: string };
    choices?: Array<{ message?: { content?: string } }>;
  };

  if (!res.ok) {
    throw new Error(data.error?.message || `OpenAI error ${res.status}`);
  }

  const content = data.choices?.[0]?.message?.content?.trim();
  if (!content) throw new Error("Empty OpenAI response");
  return JSON.parse(content) as T;
}

export async function guideCurrencyChange(input: {
  fromCurrency: string;
  toCurrency: string;
  context?: string;
  amountMajor?: number;
  convertedAmountMajor?: number;
  rate?: number;
}) {
  return openAiChatJson<{
    summary: string;
    tips: string[];
    suggestedLabel: string;
    approxNote: string | null;
  }>({
    model: defaultModel(),
    messages: [
      {
        role: "system",
        content: `You help FinTrack users when they switch wallet/loan/bill/transfer currency between UAE (AED) and India (INR) or others.
Reply ONLY JSON:
{
  "summary": "1 short sentence about the switch",
  "tips": ["2-4 practical tips"],
  "suggestedLabel": "short UI label like AED EMI or INR transfer",
  "approxNote": "optional FX note or null — if convertedAmountMajor/rate are provided, mention them; do not invent live rates"
}
Emphasize: loan principal & EMI stay in the chosen currency; pay from a matching wallet; AED↔INR transfers need the destination amount.`,
      },
      {
        role: "user",
        content: JSON.stringify({
          fromCurrency: input.fromCurrency.toUpperCase(),
          toCurrency: input.toCurrency.toUpperCase(),
          context: input.context ?? "general",
          amountMajor: input.amountMajor ?? null,
          convertedAmountMajor: input.convertedAmountMajor ?? null,
          rate: input.rate ?? null,
        }),
      },
    ],
  });
}

export async function autofillFinanceFields(input: {
  kind: "transaction" | "loan" | "bill" | "product";
  prompt: string;
  preferredCurrency?: string;
}) {
  return openAiChatJson<{
    name: string | null;
    description: string | null;
    categoryHint: string | null;
    currency: string | null;
    amount: number | null;
    lender: string | null;
    tenureMonths: number | null;
    dueDay: number | null;
    interestRatePercent: number | null;
    notes: string | null;
  }>({
    model: autofillModel(),
    temperature: 0.2,
    messages: [
      {
        role: "system",
        content: `You autofill FinTrack finance forms from a short user prompt.
Supported kinds: transaction, loan, bill, product (treat product as a purchasable expense item).
Reply ONLY JSON with keys:
name, description, categoryHint, currency (ISO like AED/USD/INR), amount (major units number),
lender, tenureMonths, dueDay (1-28), interestRatePercent, notes.
Use null when unknown. Prefer user's preferredCurrency when sensible.
For loans: if the prompt says India/INR use INR; if UAE/Dubai/AED use AED. Amount must be in that currency (do not mix).`,
      },
      {
        role: "user",
        content: JSON.stringify({
          kind: input.kind,
          prompt: input.prompt,
          preferredCurrency: input.preferredCurrency ?? "AED",
        }),
      },
    ],
  });
}
