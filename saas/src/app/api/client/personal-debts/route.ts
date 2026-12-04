import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  counterparty: z.string().min(1),
  direction: z.enum(["borrowed", "lent"]),
  principal: z.number().positive(),
  currency: z.string().default("AED"),
  notes: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.personalDebt.findMany({
      where: { organizationId: session.organizationId },
      include: { repayments: { orderBy: { paidAt: "desc" }, take: 3 } },
      orderBy: { createdAt: "desc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list debts");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const principalMinor = toMinor(body.principal);
    const row = await prisma.personalDebt.create({
      data: {
        organizationId: session.organizationId,
        counterparty: body.counterparty.trim(),
        direction: body.direction,
        principalMinor,
        outstandingMinor: principalMinor,
        currency: body.currency,
        notes: body.notes?.trim() || null,
      },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create debt");
  }
}
