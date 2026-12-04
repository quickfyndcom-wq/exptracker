import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  loanId: z.string().min(1),
  installmentId: z.string().optional(),
  amount: z.number().positive().optional(),
  walletId: z.string().optional(),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());

    const result = await prisma.$transaction(async (db) => {
      const loan = await db.loan.findFirst({
        where: { id: body.loanId, organizationId: session.organizationId },
        include: {
          installments: {
            where: { status: "unpaid" },
            orderBy: { sequence: "asc" },
            take: 1,
          },
        },
      });
      if (!loan) throw new Error("NOT_FOUND");

      const installment =
        (body.installmentId
          ? await db.loanInstallment.findFirst({
              where: { id: body.installmentId, loanId: loan.id },
            })
          : null) || loan.installments[0];

      const amountMinor = body.amount
        ? toMinor(body.amount)
        : installment?.totalMinor || loan.emiMinor;
      const principalMinor = installment?.principalMinor || amountMinor;
      const interestMinor = Math.max(0, amountMinor - principalMinor);
      const walletId = body.walletId || loan.walletId;

      const payment = await db.loanPayment.create({
        data: {
          loanId: loan.id,
          installmentId: installment?.id || null,
          amountMinor,
          principalMinor,
          interestMinor,
          currency: loan.currency,
          walletId: walletId || null,
        },
      });

      if (installment) {
        await db.loanInstallment.update({
          where: { id: installment.id },
          data: { status: "paid", paidAt: new Date() },
        });
      }

      const updated = await db.loan.update({
        where: { id: loan.id },
        data: {
          outstandingMinor: { decrement: principalMinor },
          status:
            loan.outstandingMinor - principalMinor <= 0 ? "closed" : "active",
        },
        include: {
          installments: { where: { status: "unpaid" }, orderBy: { sequence: "asc" }, take: 3 },
        },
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
            currency: loan.currency,
            occurredAt: new Date(),
            merchant: loan.name,
            description: "Loan EMI payment",
            walletId,
            createdById: session.sub,
          },
        });
      }

      return { payment, loan: updated };
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Loan not found", 404);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to pay loan");
  }
}
