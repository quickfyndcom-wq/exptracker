import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  debtId: z.string().min(1),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());

    const debt = await prisma.personalDebt.findFirst({
      where: {
        id: body.debtId,
        organizationId: session.organizationId,
        status: { notIn: ["deleted", "closed"] },
      },
    });
    if (!debt) return jsonError("Debt not found", 404);
    if (debt.interestRatePercent <= 0) {
      return jsonError("Set an interest % on this debt first", 400);
    }
    if (debt.outstandingMinor <= 0) {
      return jsonError("No principal left to charge interest on", 400);
    }

    const add = Math.round(
      (debt.outstandingMinor * debt.interestRatePercent) / 100,
    );
    if (add <= 0) return jsonError("Interest amount is zero", 400);

    const updated = await prisma.personalDebt.update({
      where: { id: debt.id },
      data: {
        accruedInterestMinor: debt.accruedInterestMinor + add,
        lastInterestAt: new Date(),
      },
    });

    return jsonOk({
      debt: updated,
      interestAddedMinor: add,
      note: `Charged ${debt.interestRatePercent}% on remaining principal. Next charge uses the new principal after you repay.`,
    });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to accrue interest");
  }
}
