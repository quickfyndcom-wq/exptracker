import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  salaryScheduleId: z.string().optional(),
  amount: z.number().positive(),
  currency: z.string().default("AED"),
  expectedAt: z.string().datetime().optional(),
  confirm: z.boolean().default(false),
  notes: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.incomeRecord.findMany({
      where: { organizationId: session.organizationId },
      include: { salarySchedule: true },
      orderBy: { expectedAt: "desc" },
      take: 50,
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list income records");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const expectedAt = body.expectedAt ? new Date(body.expectedAt) : new Date();
    const amountMinor = toMinor(body.amount);

    const result = await prisma.$transaction(async (db) => {
      const schedule = body.salaryScheduleId
        ? await db.salarySchedule.findFirst({
            where: {
              id: body.salaryScheduleId,
              organizationId: session.organizationId,
            },
          })
        : null;

      const record = await db.incomeRecord.create({
        data: {
          organizationId: session.organizationId,
          salaryScheduleId: schedule?.id ?? null,
          status: body.confirm ? "received" : "expected",
          amountMinor,
          currency: body.currency,
          expectedAt,
          receivedAt: body.confirm ? new Date() : null,
          notes: body.notes?.trim() || null,
        },
        include: { salarySchedule: true },
      });

      if (body.confirm && schedule?.walletId) {
        await db.wallet.update({
          where: { id: schedule.walletId },
          data: { balanceMinor: { increment: amountMinor } },
        });
        await db.transaction.create({
          data: {
            organizationId: session.organizationId,
            type: "income",
            amountMinor,
            currency: body.currency,
            occurredAt: new Date(),
            merchant: schedule.employer,
            description: "Salary received",
            walletId: schedule.walletId,
            createdById: session.sub,
          },
        });
      }

      return record;
    });

    return jsonOk(result, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create income record");
  }
}
