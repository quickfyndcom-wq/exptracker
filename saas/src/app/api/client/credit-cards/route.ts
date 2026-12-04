import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  name: z.string().min(1),
  bankName: z.string().optional(),
  lastFour: z.string().max(4).optional(),
  walletId: z.string().optional(),
  creditLimit: z.number().default(0),
  outstanding: z.number().default(0),
  currency: z.string().default("AED"),
  billingDay: z.number().int().min(1).max(28).default(1),
  paymentDueDay: z.number().int().min(1).max(28).default(20),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.creditCard.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      include: { wallet: true },
      orderBy: { name: "asc" },
    });
    return jsonOk(
      rows.map((c) => ({
        ...c,
        availableMinor: Math.max(0, c.creditLimitMinor - c.outstandingMinor),
        utilization:
          c.creditLimitMinor > 0
            ? Math.round((c.outstandingMinor / c.creditLimitMinor) * 100)
            : 0,
      })),
    );
  } catch (e) {
    return clientCatch(e, "Failed to list credit cards");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.creditCard.create({
      data: {
        organizationId: session.organizationId,
        name: body.name.trim(),
        bankName: body.bankName?.trim() || null,
        lastFour: body.lastFour?.trim() || null,
        walletId: body.walletId || null,
        creditLimitMinor: toMinor(body.creditLimit),
        outstandingMinor: toMinor(body.outstanding),
        currency: body.currency,
        billingDay: body.billingDay,
        paymentDueDay: body.paymentDueDay,
      },
      include: { wallet: true },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create credit card");
  }
}
