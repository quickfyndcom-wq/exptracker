import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  name: z.string().min(1),
  categoryId: z.string().optional(),
  limit: z.number().positive(),
  currency: z.string().default("AED"),
  period: z.string().default("monthly"),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const startOfMonth = new Date();
    startOfMonth.setDate(1);
    startOfMonth.setHours(0, 0, 0, 0);

    const [budgets, monthTx] = await Promise.all([
      prisma.budget.findMany({
        where: { organizationId: session.organizationId, isActive: true },
        include: { category: true },
        orderBy: { name: "asc" },
      }),
      prisma.transaction.findMany({
        where: {
          organizationId: session.organizationId,
          type: "expense",
          occurredAt: { gte: startOfMonth },
        },
      }),
    ]);

    const enriched = budgets.map((b) => {
      const spent = monthTx
        .filter((t) => (b.categoryId ? t.categoryId === b.categoryId : true))
        .reduce((s, t) => s + t.amountMinor, 0);
      return {
        ...b,
        spentMinor: b.categoryId
          ? monthTx
              .filter((t) => t.categoryId === b.categoryId)
              .reduce((s, t) => s + t.amountMinor, 0)
          : spent,
        remainingMinor: b.limitMinor - (b.categoryId
          ? monthTx
              .filter((t) => t.categoryId === b.categoryId)
              .reduce((s, t) => s + t.amountMinor, 0)
          : spent),
      };
    });

    return jsonOk(enriched);
  } catch (e) {
    return clientCatch(e, "Failed to list budgets");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.budget.create({
      data: {
        organizationId: session.organizationId,
        name: body.name.trim(),
        categoryId: body.categoryId || null,
        limitMinor: toMinor(body.limit),
        currency: body.currency,
        period: body.period,
      },
      include: { category: true },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create budget");
  }
}
