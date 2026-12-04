import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const createSchema = z.object({
  type: z.enum(["expense", "income"]),
  amount: z.number().positive(),
  currency: z.string().default("AED"),
  occurredAt: z.string().datetime().optional(),
  merchant: z.string().optional(),
  description: z.string().optional(),
  paymentMethod: z.string().optional(),
  receiptUrl: z.string().url().optional(),
  categoryId: z.string().optional(),
  walletId: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const transactions = await prisma.transaction.findMany({
      where: { organizationId: session.organizationId },
      orderBy: { occurredAt: "desc" },
      take: 100,
      include: { category: true, wallet: true },
    });
    return jsonOk(transactions);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list transactions", 500);
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = createSchema.parse(await req.json());
    const amountMinor = toMinor(body.amount);
    const occurredAt = body.occurredAt ? new Date(body.occurredAt) : new Date();

    const tx = await prisma.$transaction(async (db) => {
      const created = await db.transaction.create({
        data: {
          organizationId: session.organizationId,
          type: body.type,
          amountMinor,
          currency: body.currency,
          occurredAt,
          merchant: body.merchant,
          description: body.description,
          paymentMethod: body.paymentMethod,
          receiptUrl: body.receiptUrl,
          categoryId: body.categoryId,
          walletId: body.walletId,
          createdById: session.sub,
        },
        include: { category: true, wallet: true },
      });

      if (body.walletId) {
        const delta = body.type === "income" ? amountMinor : -amountMinor;
        await db.wallet.update({
          where: { id: body.walletId },
          data: { balanceMinor: { increment: delta } },
        });
      }

      return created;
    });

    return jsonOk(tx, { status: 201 });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to create transaction", 500);
  }
}
