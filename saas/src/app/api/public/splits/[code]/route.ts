import { z } from "zod";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

type Ctx = { params: Promise<{ code: string }> };

export async function GET(_req: Request, ctx: Ctx) {
  try {
    const { code } = await ctx.params;
    const split = await prisma.expenseSplit.findFirst({
      where: { inviteCode: code, status: { not: "deleted" } },
      include: {
        members: { orderBy: { createdAt: "asc" } },
        settlements: { orderBy: { paidAt: "desc" }, take: 10 },
      },
    });
    if (!split) return jsonError("Split not found", 404);
    return jsonOk({
      id: split.id,
      title: split.title,
      totalMinor: split.totalMinor,
      currency: split.currency,
      splitMode: split.splitMode,
      status: split.status,
      createdByName: split.createdByName,
      notes: split.notes,
      inviteCode: split.inviteCode,
      members: split.members.map((m) => ({
        id: m.id,
        displayName: m.displayName,
        shareMinor: m.shareMinor,
        paidMinor: m.paidMinor,
        role: m.role,
        status: m.status,
        remainingMinor: Math.max(0, m.shareMinor - m.paidMinor),
      })),
      settlements: split.settlements,
    });
  } catch {
    return jsonError("Failed to load split", 500);
  }
}

const settleSchema = z.object({
  memberId: z.string().min(1),
  amount: z.number().positive().optional(),
  method: z.enum(["mark", "cash", "transfer"]).default("mark"),
  notes: z.string().optional(),
});

/** Public settle from the invite link (no login required). */
export async function POST(req: Request, ctx: Ctx) {
  try {
    const { code } = await ctx.params;
    const body = settleSchema.parse(await req.json());
    const split = await prisma.expenseSplit.findFirst({
      where: { inviteCode: code, status: { not: "deleted" } },
      include: { members: true },
    });
    if (!split) return jsonError("Split not found", 404);

    const member = split.members.find((m) => m.id === body.memberId);
    if (!member) return jsonError("Member not found", 404);

    const remaining = Math.max(0, member.shareMinor - member.paidMinor);
    const amountMinor =
      body.amount != null ? toMinor(body.amount) : remaining;
    if (amountMinor <= 0) return jsonError("Nothing left to settle", 400);
    if (amountMinor > remaining) {
      return jsonError("Amount exceeds remaining share", 400);
    }

    const result = await prisma.$transaction(async (db) => {
      const settlement = await db.splitSettlement.create({
        data: {
          splitId: split.id,
          memberId: member.id,
          amountMinor,
          currency: split.currency,
          method: body.method,
          notes: body.notes?.trim() || null,
        },
      });
      const paidMinor = member.paidMinor + amountMinor;
      await db.splitMember.update({
        where: { id: member.id },
        data: {
          paidMinor,
          status: paidMinor >= member.shareMinor ? "settled" : "owing",
        },
      });
      const members = await db.splitMember.findMany({
        where: { splitId: split.id },
      });
      const allSettled = members.every((m) => m.status === "settled");
      const updated = await db.expenseSplit.update({
        where: { id: split.id },
        data: { status: allSettled ? "settled" : "open" },
        include: { members: true },
      });

      if (split.organizationId) {
        await db.appNotification.create({
          data: {
            organizationId: split.organizationId,
            kind: "split_settlement",
            title: `${member.displayName} paid on ${split.title}`,
            body: `Via invite link · ${(amountMinor / 100).toFixed(2)} ${split.currency}`,
            href: "/app/splits",
            sourceType: "expense_split",
            sourceId: split.id,
          },
        });
      }

      return { settlement, split: updated };
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to settle", 500);
  }
}
