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

function periodInterestMinor(principalMinor: number, ratePercent: number) {
  if (principalMinor <= 0 || ratePercent <= 0) return 0;
  return Math.round((principalMinor * ratePercent) / 100);
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const amountMinor = toMinor(body.amount);

    const result = await prisma.$transaction(async (db) => {
      const debt = await db.personalDebt.findFirst({
        where: {
          id: body.debtId,
          organizationId: session.organizationId,
          status: { not: "deleted" },
        },
      });
      if (!debt) throw new Error("NOT_FOUND");

      const interestDue = debt.accruedInterestMinor;
      const principalDue = debt.outstandingMinor;
      const totalDue = interestDue + principalDue;
      if (amountMinor > totalDue) {
        throw new Error("OVERPAY");
      }

      // Interest first, then principal (reducing balance).
      const interestApplied = Math.min(amountMinor, interestDue);
      const principalApplied = Math.min(
        amountMinor - interestApplied,
        principalDue,
      );

      const repayment = await db.debtRepayment.create({
        data: {
          debtId: debt.id,
          amountMinor,
          principalAppliedMinor: principalApplied,
          interestAppliedMinor: interestApplied,
          currency: debt.currency,
          notes: body.notes?.trim() || null,
        },
      });

      const nextPrincipal = Math.max(0, principalDue - principalApplied);
      const nextInterest = Math.max(0, interestDue - interestApplied);
      const updated = await db.personalDebt.update({
        where: { id: debt.id },
        data: {
          outstandingMinor: nextPrincipal,
          accruedInterestMinor: nextInterest,
          status: nextPrincipal <= 0 && nextInterest <= 0 ? "closed" : "open",
        },
        include: { repayments: { orderBy: { paidAt: "desc" }, take: 3 } },
      });

      return {
        repayment,
        debt: updated,
        split: { interestApplied, principalApplied },
        nextMonthInterestMinor: periodInterestMinor(
          nextPrincipal,
          debt.interestRatePercent,
        ),
      };
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Debt not found", 404);
    }
    if (e instanceof Error && e.message === "OVERPAY") {
      return jsonError(
        "Amount exceeds interest due + remaining principal",
        400,
      );
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to record repayment");
  }
}
