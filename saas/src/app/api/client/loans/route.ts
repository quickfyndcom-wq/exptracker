import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";
import { addMonths } from "date-fns";

const schema = z.object({
  name: z.string().min(1),
  lender: z.string().optional(),
  principal: z.number().positive(),
  interestRatePercent: z.number().default(0),
  emi: z.number().default(0),
  currency: z.string().default("AED"),
  tenureMonths: z.number().int().min(1).max(480).default(12),
  walletId: z.string().optional(),
  startDate: z.string().datetime().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.loan.findMany({
      where: { organizationId: session.organizationId },
      include: {
        installments: { orderBy: { sequence: "asc" }, take: 6 },
        wallet: true,
      },
      orderBy: { createdAt: "desc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list loans");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const principalMinor = toMinor(body.principal);
    const emiMinor = toMinor(body.emi || body.principal / body.tenureMonths);
    const startDate = body.startDate ? new Date(body.startDate) : new Date();

    const loan = await prisma.$transaction(async (db) => {
      const created = await db.loan.create({
        data: {
          organizationId: session.organizationId,
          name: body.name.trim(),
          lender: body.lender?.trim() || null,
          principalMinor,
          outstandingMinor: principalMinor,
          interestRateBps: Math.round(body.interestRatePercent * 100),
          emiMinor,
          currency: body.currency,
          startDate,
          tenureMonths: body.tenureMonths,
          walletId: body.walletId || null,
        },
      });

      const installments = Array.from({ length: body.tenureMonths }, (_, i) => ({
        loanId: created.id,
        sequence: i + 1,
        dueDate: addMonths(startDate, i + 1),
        principalMinor: Math.round(principalMinor / body.tenureMonths),
        interestMinor: 0,
        totalMinor: emiMinor,
        status: "unpaid",
      }));
      await db.loanInstallment.createMany({ data: installments });

      return db.loan.findUnique({
        where: { id: created.id },
        include: {
          installments: { orderBy: { sequence: "asc" }, take: 6 },
          wallet: true,
        },
      });
    });

    return jsonOk(loan, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create loan");
  }
}

export async function DELETE(req: Request) {
  try {
    const session = await requireClient(req);
    const { searchParams } = new URL(req.url);
    const id = searchParams.get("id");
    if (!id) return jsonError("Loan id required");

    const loan = await prisma.loan.findFirst({
      where: { id, organizationId: session.organizationId },
    });
    if (!loan) return jsonError("Loan not found", 404);

    await prisma.$transaction(async (db) => {
      await db.loanInstallment.deleteMany({ where: { loanId: id } });
      await db.loan.delete({ where: { id } });
    });
    return jsonOk({ ok: true });
  } catch (e) {
    return clientCatch(e, "Failed to delete loan");
  }
}
