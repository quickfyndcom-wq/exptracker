import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const accountTypes = [
  "current",
  "savings",
  "salary",
  "cash",
  "creditCard",
  "fixedDeposit",
  "digitalWallet",
] as const;

const createSchema = z.object({
  name: z.string().min(1),
  type: z.enum(accountTypes).default("current"),
  bankName: z.string().optional(),
  nickname: z.string().optional(),
  lastFour: z.string().max(4).optional(),
  countryCode: z.string().min(2).max(3).default("AE"),
  currency: z.string().default("AED"),
  balance: z.number().default(0),
  notes: z.string().optional(),
  colorHex: z.string().optional(),
  includeInTotal: z.boolean().default(true),
});

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const wallets = await prisma.wallet.findMany({
      where: { organizationId: session.organizationId, isActive: true },
      orderBy: [{ countryCode: "asc" }, { name: "asc" }],
    });
    return jsonOk(wallets);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list wallets", 500);
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = createSchema.parse(await req.json());
    const needsBank = ["current", "savings", "salary", "creditCard", "fixedDeposit", "digitalWallet"].includes(
      body.type,
    );
    if (needsBank && !body.bankName?.trim()) {
      return jsonError("Enter the bank or provider name");
    }

    const balanceMinor = toMinor(body.balance);
    const name =
      body.name.trim() ||
      body.nickname?.trim() ||
      body.type;

    const wallet = await prisma.wallet.create({
      data: {
        organizationId: session.organizationId,
        name,
        type: body.type,
        bankName: body.bankName?.trim() || null,
        nickname: body.nickname?.trim() || null,
        lastFour: body.lastFour?.trim() || null,
        countryCode: body.countryCode.toUpperCase(),
        currency: body.currency,
        openingBalanceMinor: balanceMinor,
        openingBalanceDate: new Date(),
        balanceMinor,
        notes: body.notes?.trim() || null,
        colorHex: body.colorHex ?? typeColor(body.type),
        includeInTotal: body.includeInTotal,
      },
    });
    return jsonOk(wallet, { status: 201 });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to create wallet", 500);
  }
}

function typeColor(type: string) {
  switch (type) {
    case "cash":
      return "#F4B860";
    case "savings":
      return "#4C8BF5";
    case "salary":
      return "#0F9F86";
    case "creditCard":
      return "#E25C4A";
    case "digitalWallet":
      return "#9B7EDE";
    default:
      return "#0F9F86";
  }
}
