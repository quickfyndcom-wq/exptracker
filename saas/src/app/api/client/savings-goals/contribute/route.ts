import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  goalId: z.string().min(1),
  amount: z.number().positive(),
  walletId: z.string().optional(),
  notes: z.string().optional(),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const amountMinor = toMinor(body.amount);

    const result = await prisma.$transaction(async (db) => {
      const goal = await db.savingsGoal.findFirst({
        where: { id: body.goalId, organizationId: session.organizationId },
      });
      if (!goal) throw new Error("NOT_FOUND");

      const walletId = body.walletId || goal.walletId;
      const contribution = await db.savingsContribution.create({
        data: {
          goalId: goal.id,
          walletId: walletId || null,
          amountMinor,
          currency: goal.currency,
          notes: body.notes?.trim() || null,
        },
      });

      const updated = await db.savingsGoal.update({
        where: { id: goal.id },
        data: { savedMinor: { increment: amountMinor } },
        include: { wallet: true, contributions: { orderBy: { occurredAt: "desc" }, take: 5 } },
      });

      if (walletId) {
        await db.wallet.update({
          where: { id: walletId },
          data: { balanceMinor: { decrement: amountMinor } },
        });
        await db.transaction.create({
          data: {
            organizationId: session.organizationId,
            type: "expense",
            amountMinor,
            currency: goal.currency,
            occurredAt: new Date(),
            merchant: goal.name,
            description: "Savings contribution",
            walletId,
            createdById: session.sub,
          },
        });
      }

      return { contribution, goal: updated };
    });

    return jsonOk(result, { status: 201 });
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Savings goal not found", 404);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to contribute");
  }
}
