import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const bankTypes = new Set([
  "current",
  "savings",
  "salary",
  "digitalWallet",
  "fixedDeposit",
]);

const schema = z.discriminatedUnion("action", [
  z.object({
    action: z.literal("add"),
    amount: z.number().positive(),
    currency: z.string().min(3).max(3).optional(),
    cashWalletId: z.string().optional(),
    description: z.string().max(200).optional(),
  }),
  z.object({
    action: z.literal("withdraw"),
    amount: z.number().positive(),
    bankWalletId: z.string().min(1),
    cashWalletId: z.string().optional(),
    currency: z.string().min(3).max(3).optional(),
    /** Cash credited when currencies differ (major units). */
    destinationAmount: z.number().positive().optional(),
    description: z.string().max(200).optional(),
  }),
]);

async function ensureCashWallet(
  organizationId: string,
  currency: string,
  cashWalletId?: string,
) {
  if (cashWalletId) {
    const cash = await prisma.wallet.findFirst({
      where: {
        id: cashWalletId,
        organizationId,
        isActive: true,
        type: "cash",
      },
    });
    if (!cash) throw new Error("Cash wallet not found");
    return cash;
  }

  const existing = await prisma.wallet.findFirst({
    where: {
      organizationId,
      isActive: true,
      type: "cash",
      currency: currency.toUpperCase(),
    },
    orderBy: { createdAt: "asc" },
  });
  if (existing) return existing;

  return prisma.wallet.create({
    data: {
      organizationId,
      name: "Cash",
      type: "cash",
      currency: currency.toUpperCase(),
      countryCode: currency.toUpperCase() === "INR" ? "IN" : "AE",
      openingBalanceMinor: 0,
      balanceMinor: 0,
      colorHex: "#F4B860",
      notes: "Physical cash wallet",
      includeInTotal: true,
    },
  });
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());
    const amountMinor = toMinor(body.amount);
    const note =
      body.description?.trim() ||
      (body.action === "withdraw" ? "Cash withdrawal" : "Add cash");

    if (body.action === "add") {
      const currency = (body.currency ?? "AED").toUpperCase();
      const cash = await ensureCashWallet(
        session.organizationId,
        currency,
        body.cashWalletId,
      );
      if (cash.currency !== currency && body.currency) {
        return jsonError("Cash wallet currency mismatch", 400);
      }

      const result = await prisma.$transaction(async (db) => {
        const tx = await db.transaction.create({
          data: {
            organizationId: session.organizationId,
            type: "income",
            amountMinor,
            currency: cash.currency,
            occurredAt: new Date(),
            description: note,
            paymentMethod: "cash",
            walletId: cash.id,
            createdById: session.sub,
          },
        });
        const updated = await db.wallet.update({
          where: { id: cash.id },
          data: { balanceMinor: { increment: amountMinor } },
        });
        return { tx, cash: updated };
      });

      return jsonOk(
        {
          action: "add",
          cashWallet: result.cash,
          transactionId: result.tx.id,
        },
        { status: 201 },
      );
    }

    // withdraw: bank → cash
    const bank = await prisma.wallet.findFirst({
      where: {
        id: body.bankWalletId,
        organizationId: session.organizationId,
        isActive: true,
      },
    });
    if (!bank) return jsonError("Bank wallet not found", 404);
    if (bank.type === "cash" || !bankTypes.has(bank.type)) {
      return jsonError("Choose a bank account to withdraw from", 400);
    }
    if (bank.balanceMinor < amountMinor) {
      return jsonError(
        `Insufficient balance in ${bank.name}. Available ${(bank.balanceMinor / 100).toFixed(2)} ${bank.currency}.`,
        400,
      );
    }

    const cashCurrency = (
      body.currency ??
      bank.currency
    ).toUpperCase();
    const cash = await ensureCashWallet(
      session.organizationId,
      cashCurrency,
      body.cashWalletId,
    );
    if (cash.id === bank.id) {
      return jsonError("Bank and cash must be different wallets", 400);
    }

    const creditMinor =
      bank.currency === cash.currency
        ? amountMinor
        : body.destinationAmount != null
          ? toMinor(body.destinationAmount)
          : null;
    if (creditMinor == null) {
      return jsonError(
        "Cross-currency withdrawal needs destinationAmount (cash received)",
        400,
      );
    }

    const result = await prisma.$transaction(async (db) => {
      const outTx = await db.transaction.create({
        data: {
          organizationId: session.organizationId,
          type: "transfer",
          amountMinor,
          currency: bank.currency,
          occurredAt: new Date(),
          description: `${note} → ${cash.name}`,
          paymentMethod: "atm_withdrawal",
          walletId: bank.id,
          createdById: session.sub,
        },
      });
      const inTx = await db.transaction.create({
        data: {
          organizationId: session.organizationId,
          type: "transfer",
          amountMinor: creditMinor,
          currency: cash.currency,
          occurredAt: new Date(),
          description: `${note} from ${bank.bankName ?? bank.name}`,
          paymentMethod: "cash",
          walletId: cash.id,
          createdById: session.sub,
        },
      });
      const updatedBank = await db.wallet.update({
        where: { id: bank.id },
        data: { balanceMinor: { decrement: amountMinor } },
      });
      const updatedCash = await db.wallet.update({
        where: { id: cash.id },
        data: { balanceMinor: { increment: creditMinor } },
      });
      return { outTx, inTx, bank: updatedBank, cash: updatedCash };
    });

    return jsonOk(
      {
        action: "withdraw",
        bankWallet: result.bank,
        cashWallet: result.cash,
        bankTransactionId: result.outTx.id,
        cashTransactionId: result.inTx.id,
      },
      { status: 201 },
    );
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    if (e instanceof Error && e.message === "Cash wallet not found") {
      return jsonError(e.message, 404);
    }
    return jsonError("Cash operation failed", 500);
  }
}
