import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  name: z.string().min(1),
  strategy: z.enum(["avalanche", "snowball"]).default("avalanche"),
  monthlyBudget: z.number().default(0),
  currency: z.string().default("AED"),
  payload: z.any().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.debtPayoffPlan.findMany({
      where: { organizationId: session.organizationId },
      orderBy: { createdAt: "desc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list debt plans");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.debtPayoffPlan.create({
      data: {
        organizationId: session.organizationId,
        name: body.name.trim(),
        strategy: body.strategy,
        monthlyBudgetMinor: toMinor(body.monthlyBudget),
        currency: body.currency,
        payloadJson: JSON.stringify(body.payload ?? {}),
      },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create debt plan");
  }
}
