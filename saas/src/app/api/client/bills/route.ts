import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";
import { addMonths, setDate } from "date-fns";
import { refreshOverdueStatuses } from "@/lib/due-alerts";

const createSchema = z.object({
  name: z.string().min(1),
  amount: z.number().positive(),
  currency: z.string().default("AED"),
  frequency: z.string().default("monthly"),
  dueDay: z.number().int().min(1).max(28).default(1),
  walletId: z.string().optional(),
  categoryId: z.string().optional(),
  monthsAhead: z.number().int().min(1).max(12).default(3),
  alertEmail: z.boolean().default(true),
  alertApp: z.boolean().default(true),
  alertUpcoming: z.boolean().default(true),
  alertOverdue: z.boolean().default(true),
  alertDaysBefore: z.number().int().min(0).max(30).default(3),
});

const patchSchema = z.object({
  id: z.string().min(1),
  alertEmail: z.boolean().optional(),
  alertApp: z.boolean().optional(),
  alertUpcoming: z.boolean().optional(),
  alertOverdue: z.boolean().optional(),
  alertDaysBefore: z.number().int().min(0).max(30).optional(),
  isActive: z.boolean().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    await refreshOverdueStatuses(session.organizationId);
    const rules = await prisma.recurringPaymentRule.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      include: {
        wallet: true,
        occurrences: {
          where: { status: { in: ["due", "overdue"] } },
          orderBy: { dueDate: "asc" },
          take: 6,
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
    const body = createSchema.parse(await req.json());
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
          alertEmail: body.alertEmail,
          alertApp: body.alertApp,
          alertUpcoming: body.alertUpcoming,
          alertOverdue: body.alertOverdue,
          alertDaysBefore: body.alertDaysBefore,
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
          occurrences: { orderBy: { dueDate: "asc" }, take: 6 },
        },
      });
    });

    return jsonOk(rule, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create bill");
  }
}

export async function PATCH(req: Request) {
  try {
    const session = await requireClient(req);
    const body = patchSchema.parse(await req.json());
    const existing = await prisma.recurringPaymentRule.findFirst({
      where: { id: body.id, organizationId: session.organizationId },
    });
    if (!existing) return jsonError("Bill not found", 404);

    const updated = await prisma.recurringPaymentRule.update({
      where: { id: body.id },
      data: {
        ...(body.alertEmail !== undefined ? { alertEmail: body.alertEmail } : {}),
        ...(body.alertApp !== undefined ? { alertApp: body.alertApp } : {}),
        ...(body.alertUpcoming !== undefined
          ? { alertUpcoming: body.alertUpcoming }
          : {}),
        ...(body.alertOverdue !== undefined
          ? { alertOverdue: body.alertOverdue }
          : {}),
        ...(body.alertDaysBefore !== undefined
          ? { alertDaysBefore: body.alertDaysBefore }
          : {}),
        ...(body.isActive !== undefined ? { isActive: body.isActive } : {}),
      },
      include: {
        wallet: true,
        occurrences: {
          where: { status: { in: ["due", "overdue"] } },
          orderBy: { dueDate: "asc" },
          take: 6,
        },
      },
    });
    return jsonOk(updated);
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to update bill");
  }
}
