import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { autofillFinanceFields, openAiConfigured } from "@/lib/openai";

const schema = z.object({
  kind: z.enum(["transaction", "loan", "bill", "product"]),
  prompt: z.string().min(3).max(500),
  preferredCurrency: z.string().min(3).max(3).optional(),
});

/** AI autofill for loans, bills, expenses/products, and transactions. */
export async function POST(req: Request) {
  try {
    await requireClient(req, { allowExpiredTrial: true });
    if (!openAiConfigured()) {
      return jsonError("OpenAI is not configured on the server", 503);
    }
    const body = schema.parse(await req.json());
    const fields = await autofillFinanceFields(body);
    return jsonOk(fields);
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    if (e instanceof Error && e.message.startsWith("OpenAI")) {
      return jsonError(e.message, 502);
    }
    return clientCatch(e, "Autofill failed");
  }
}
