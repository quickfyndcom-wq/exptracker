import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  recipientId: z.string().optional(),
  walletId: z.string().optional(),
  send: z.number().positive(),
  sendCurrency: z.string().default("AED"),
  receive: z.number().default(0),
  receiveCurrency: z.string().default("INR"),
  rate: z.string().optional(),
  fee: z.number().default(0),
  provider: z.string().optional(),
  notes: z.string().optional(),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.remittance.findMany({
      where: { organizationId: session.organizationId },
      include: { recipient: true, wallet: true },
      orderBy: { occurredAt: "desc" },
      take: 50,
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list remittances");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const sendMinor = toMinor(body.send);
    const feeMinor = toMinor(body.fee);
    const totalDebit = sendMinor + feeMinor;

    const result = await prisma.$transaction(async (db) => {
      const remittance = await db.remittance.create({
        data: {
          organizationId: session.organizationId,
          recipientId: body.recipientId || null,
          walletId: body.walletId || null,
          sendMinor,
          sendCurrency: body.sendCurrency,
          receiveMinor: toMinor(body.receive),
          receiveCurrency: body.receiveCurrency,
          rate: body.rate || null,
          feeMinor,
          provider: body.provider?.trim() || null,
          notes: body.notes?.trim() || null,
        },
        include: { recipient: true, wallet: true },
      });

      if (body.walletId) {
        await db.wallet.update({
          where: { id: body.walletId },
          data: { balanceMinor: { decrement: totalDebit } },
        });
        await db.transaction.create({
          data: {
            organizationId: session.organizationId,
            type: "expense",
            amountMinor: totalDebit,
            currency: body.sendCurrency,
            occurredAt: new Date(),
            merchant: remittance.recipient?.name || "Remittance",
            description: "Family remittance",
            walletId: body.walletId,
            createdById: session.sub,
          },
        });
      }

      return remittance;
    });

    return jsonOk(result, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to record remittance");
  }
}
