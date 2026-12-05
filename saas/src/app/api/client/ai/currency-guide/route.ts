import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { guideCurrencyChange, openAiConfigured } from "@/lib/openai";

const schema = z.object({
  fromCurrency: z.string().min(3).max(3),
  toCurrency: z.string().min(3).max(3),
  context: z.string().max(80).optional(),
  amountMajor: z.number().nonnegative().optional(),
  convertedAmountMajor: z.number().nonnegative().optional(),
  rate: z.number().positive().optional(),
});

export async function POST(req: Request) {
  try {
    await requireClient(req, { allowExpiredTrial: true });
    if (!openAiConfigured()) {
      return jsonError("OpenAI is not configured on the server", 503);
    }
    const body = schema.parse(await req.json());
    const guide = await guideCurrencyChange(body);
    return jsonOk(guide);
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    if (e instanceof Error && e.message.startsWith("OpenAI")) {
      return jsonError(e.message, 502);
    }
    return clientCatch(e, "Currency guide failed");
  }
}
