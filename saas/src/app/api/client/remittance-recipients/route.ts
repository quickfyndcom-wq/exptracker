import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  name: z.string().min(1),
  countryCode: z.string().default("IN"),
  receiveCurrency: z.string().default("INR"),
  notes: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.remittanceRecipient.findMany({
      where: { organizationId: session.organizationId },
      orderBy: { name: "asc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list recipients");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const row = await prisma.remittanceRecipient.create({
      data: {
        organizationId: session.organizationId,
        name: body.name.trim(),
        countryCode: body.countryCode.toUpperCase(),
        receiveCurrency: body.receiveCurrency,
        notes: body.notes?.trim() || null,
      },
    });
    return jsonOk(row, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create recipient");
  }
}
