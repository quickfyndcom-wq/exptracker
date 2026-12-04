import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";
import { format } from "date-fns";

const schema = z.object({
  monthKey: z.string().optional(),
  kind: z.string().min(1),
  label: z.string().optional(),
  amount: z.number().default(0),
  currency: z.string().default("AED"),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const url = new URL(req.url);
    const monthKey = url.searchParams.get("monthKey") || format(new Date(), "yyyy-MM");
    const rows = await prisma.plannerAllocation.findMany({
      where: { organizationId: session.organizationId, monthKey },
      orderBy: { kind: "asc" },
    });
    const totals = rows.reduce(
      (acc, r) => {
        acc[r.kind] = (acc[r.kind] || 0) + r.amountMinor;
        acc.all += r.amountMinor;
        return acc;
      },
      { all: 0 } as Record<string, number>,
    );
    return jsonOk({ monthKey, allocations: rows, totals });
  } catch (e) {
    return clientCatch(e, "Failed to load planner");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const monthKey = body.monthKey || format(new Date(), "yyyy-MM");
    const label = body.label?.trim() || null;
    const row = await prisma.plannerAllocation.upsert({
      where: {
        organizationId_monthKey_kind_label: {
          organizationId: session.organizationId,
          monthKey,
          kind: body.kind,
          label: label ?? "",
        },
      },
      create: {
        organizationId: session.organizationId,
        monthKey,
        kind: body.kind,
        label: label ?? "",
        amountMinor: toMinor(body.amount),
        currency: body.currency,
      },
      update: {
        amountMinor: toMinor(body.amount),
        currency: body.currency,
      },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to save planner allocation");
  }
}
