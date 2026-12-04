import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  creditCardId: z.string().min(1),
  amount: z.number().positive(),
  walletId: z.string().min(1),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const amountMinor = toMinor(body.amount);

    const result = await prisma.$transaction(async (db) => {
      const card = await db.creditCard.findFirst({
        where: { id: body.creditCardId, organizationId: session.organizationId },
      });
      if (!card) throw new Error("NOT_FOUND");

      const updated = await db.creditCard.update({
        where: { id: card.id },
        data: {
          outstandingMinor: {
            decrement: Math.min(amountMinor, card.outstandingMinor),
          },
        },
        include: { wallet: true },
      });

      await db.wallet.update({
        where: { id: body.walletId },
        data: { balanceMinor: { decrement: amountMinor } },
      });
      await db.transaction.create({
        data: {
          organizationId: session.organizationId,
          type: "expense",
          amountMinor,
          currency: card.currency,
          occurredAt: new Date(),
          merchant: card.name,
          description: "Credit card repayment",
          walletId: body.walletId,
          createdById: session.sub,
        },
      });

      return updated;
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Credit card not found", 404);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to repay card");
  }
}
