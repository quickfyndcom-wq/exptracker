import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";
import { addMonths, setDate } from "date-fns";

const schema = z.object({
  name: z.string().min(1),
  amount: z.number().positive(),
  currency: z.string().default("AED"),
  frequency: z.string().default("monthly"),
  dueDay: z.number().int().min(1).max(28).default(1),
  walletId: z.string().optional(),
  categoryId: z.string().optional(),
  monthsAhead: z.number().int().min(1).max(12).default(3),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rules = await prisma.recurringPaymentRule.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      include: {
        wallet: true,
        occurrences: {
          where: { status: { in: ["due", "overdue"] } },
          orderBy: { dueDate: "asc" },
          take: 3,
        },
      },
      orderBy: { name: "asc" },
    });
    return jsonOk(rules);
  } catch (e) {
    return clientCatch(e, "Failed to list bills");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const amountMinor = toMinor(body.amount);
    const now = new Date();

    const rule = await prisma.$transaction(async (db) => {
      const created = await db.recurringPaymentRule.create({
        data: {
          organizationId: session.organizationId,
          name: body.name.trim(),
          amountMinor,
          currency: body.currency,
          frequency: body.frequency,
          dueDay: body.dueDay,
          walletId: body.walletId || null,
          categoryId: body.categoryId || null,
        },
      });

      const occurrences = Array.from({ length: body.monthsAhead }, (_, i) => {
        const base = addMonths(now, i);
        const dueDate = setDate(base, Math.min(body.dueDay, 28));
        return {
          ruleId: created.id,
          dueDate,
          status: dueDate < now ? "overdue" : "due",
          amountMinor,
          currency: body.currency,
        };
      });
      await db.recurringPaymentOccurrence.createMany({ data: occurrences });

      return db.recurringPaymentRule.findUnique({
        where: { id: created.id },
        include: {
          wallet: true,
          occurrences: { orderBy: { dueDate: "asc" }, take: 3 },
        },
      });
    });

    return jsonOk(rule, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create bill");
  }
}
