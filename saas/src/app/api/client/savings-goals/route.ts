import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  name: z.string().min(1),
  target: z.number().positive(),
  currency: z.string().default("AED"),
  walletId: z.string().optional(),
  deadline: z.string().datetime().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.savingsGoal.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      include: { wallet: true, contributions: { orderBy: { occurredAt: "desc" }, take: 5 } },
      orderBy: { name: "asc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list savings goals");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.savingsGoal.create({
      data: {
        organizationId: session.organizationId,
        name: body.name.trim(),
        targetMinor: toMinor(body.target),
        currency: body.currency,
        walletId: body.walletId || null,
        deadline: body.deadline ? new Date(body.deadline) : null,
      },
      include: { wallet: true },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create savings goal");
  }
}
