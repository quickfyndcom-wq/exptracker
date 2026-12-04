import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  occurrenceId: z.string().min(1),
  walletId: z.string().optional(),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());

    const result = await prisma.$transaction(async (db) => {
      const occurrence = await db.recurringPaymentOccurrence.findFirst({
        where: { id: body.occurrenceId },
        include: { rule: true },
      });
      if (!occurrence || occurrence.rule.organizationId !== session.organizationId) {
        throw new Error("NOT_FOUND");
      }

      const updated = await db.recurringPaymentOccurrence.update({
        where: { id: occurrence.id },
        data: { status: "paid", paidAt: new Date() },
        include: { rule: true },
      });

      const walletId = body.walletId || occurrence.rule.walletId;
      if (walletId) {
        await db.wallet.update({
          where: { id: walletId },
          data: { balanceMinor: { decrement: occurrence.amountMinor } },
        });
        await db.transaction.create({
          data: {
            organizationId: session.organizationId,
            type: "expense",
            amountMinor: occurrence.amountMinor,
            currency: occurrence.currency,
            occurredAt: new Date(),
            merchant: occurrence.rule.name,
            description: "Bill payment",
            categoryId: occurrence.rule.categoryId,
            walletId,
            createdById: session.sub,
          },
        });
      }

      return updated;
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Occurrence not found", 404);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to pay bill");
  }
}
