import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  debtId: z.string().min(1),
  amount: z.number().positive(),
  notes: z.string().optional(),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const amountMinor = toMinor(body.amount);

    const result = await prisma.$transaction(async (db) => {
      const debt = await db.personalDebt.findFirst({
        where: { id: body.debtId, organizationId: session.organizationId },
      });
      if (!debt) throw new Error("NOT_FOUND");

      const repayment = await db.debtRepayment.create({
        data: {
          debtId: debt.id,
          amountMinor,
          currency: debt.currency,
          notes: body.notes?.trim() || null,
        },
      });

      const next = Math.max(0, debt.outstandingMinor - amountMinor);
      const updated = await db.personalDebt.update({
        where: { id: debt.id },
        data: {
          outstandingMinor: next,
          status: next <= 0 ? "closed" : "open",
        },
        include: { repayments: { orderBy: { paidAt: "desc" }, take: 3 } },
      });

      return { repayment, debt: updated };
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Debt not found", 404);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to record repayment");
  }
}
