import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  employer: z.string().min(1),
  net: z.number().positive(),
  currency: z.string().default("AED"),
  salaryDay: z.number().int().min(1).max(28).default(1),
  walletId: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.salarySchedule.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      include: { wallet: true },
      orderBy: { employer: "asc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list salary schedules");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.salarySchedule.create({
      data: {
        organizationId: session.organizationId,
        employer: body.employer.trim(),
        netMinor: toMinor(body.net),
        currency: body.currency,
        salaryDay: body.salaryDay,
        walletId: body.walletId || null,
      },
      include: { wallet: true },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create salary schedule");
  }
}
