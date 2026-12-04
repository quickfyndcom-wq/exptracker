import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  name: z.string().min(1),
  kind: z.string().default("salary"),
  amount: z.number().default(0),
  currency: z.string().default("AED"),
  notes: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.incomeSource.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      orderBy: { name: "asc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list income sources");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.incomeSource.create({
      data: {
        organizationId: session.organizationId,
        name: body.name.trim(),
        kind: body.kind,
        amountMinor: toMinor(body.amount),
        currency: body.currency,
        notes: body.notes?.trim() || null,
      },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create income source");
  }
}
