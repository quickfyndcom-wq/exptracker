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
    if (!body.walletId) {
      return jsonError("Choose a bank / wallet to deduct from", 400);
    }

    const sendCurrency = body.sendCurrency.toUpperCase();
    const receiveCurrency = body.receiveCurrency.toUpperCase();
    const sendMinor = toMinor(body.send);
    const feeMinor = toMinor(body.fee);
    const totalDebit = sendMinor + feeMinor;

    const wallet = await prisma.wallet.findFirst({
      where: {
        id: body.walletId,
        organizationId: session.organizationId,
        isActive: true,
      },
    });
    if (!wallet) return jsonError("Wallet not found", 404);
    if (wallet.currency.toUpperCase() !== sendCurrency) {
      return jsonError(
        `Selected wallet is ${wallet.currency}. Pick a ${sendCurrency} wallet.`,
        400,
      );
    }
    if (wallet.balanceMinor < totalDebit) {
      return jsonError(
        `Insufficient balance in ${wallet.name}. Available ${(wallet.balanceMinor / 100).toFixed(2)} ${wallet.currency}.`,
        400,
      );
    }

    const result = await prisma.$transaction(async (db) => {
      const remittance = await db.remittance.create({
        data: {
          organizationId: session.organizationId,
          recipientId: body.recipientId || null,
          walletId: body.walletId,
          sendMinor,
          sendCurrency,
          receiveMinor: toMinor(
            sendCurrency === "INR" && body.receive <= 0 ? body.send : body.receive,
          ),
          receiveCurrency,
          rate: sendCurrency === "INR" ? "1" : body.rate || null,
          feeMinor,
          provider: body.provider?.trim() || null,
          notes: body.notes?.trim() || null,
        },
        include: { recipient: true, wallet: true },
      });

      await db.wallet.update({
        where: { id: body.walletId! },
        data: { balanceMinor: { decrement: totalDebit } },
      });
      await db.transaction.create({
        data: {
          organizationId: session.organizationId,
          type: "expense",
          amountMinor: totalDebit,
          currency: sendCurrency,
          occurredAt: new Date(),
          merchant: remittance.recipient?.name || "Family support",
          description: `Family support · from ${wallet.name}`,
          paymentMethod: "Bank transfer",
          walletId: body.walletId,
          createdById: session.sub,
        },
      });

      return remittance;
    });

    return jsonOk(result, { status: 201 });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to record remittance");
  }
}
