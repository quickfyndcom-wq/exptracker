import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";

const schema = z.object({
  splitId: z.string().min(1),
  memberId: z.string().min(1),
  amount: z.number().positive().optional(),
  method: z.enum(["mark", "cash", "transfer"]).default("mark"),
  notes: z.string().optional(),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = schema.parse(await req.json());

    const result = await prisma.$transaction(async (db) => {
      const split = await db.expenseSplit.findFirst({
        where: {
          id: body.splitId,
          organizationId: session.organizationId,
          status: { not: "deleted" },
        },
        include: { members: true },
      });
      if (!split) throw new Error("NOT_FOUND");

      const member = split.members.find((m) => m.id === body.memberId);
      if (!member) throw new Error("MEMBER");

      const remaining = Math.max(0, member.shareMinor - member.paidMinor);
      const amountMinor =
        body.amount != null ? toMinor(body.amount) : remaining;
      if (amountMinor <= 0) throw new Error("ZERO");
      if (amountMinor > remaining) throw new Error("OVER");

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
      const status = paidMinor >= member.shareMinor ? "settled" : "owing";
      await db.splitMember.update({
        where: { id: member.id },
        data: { paidMinor, status },
      });

      const members = await db.splitMember.findMany({
        where: { splitId: split.id },
      });
      const allSettled = members.every((m) => m.status === "settled");
      const updated = await db.expenseSplit.update({
        where: { id: split.id },
        data: { status: allSettled ? "settled" : "open" },
        include: { members: true, settlements: { orderBy: { paidAt: "desc" } } },
      });

      await db.appNotification.create({
        data: {
          organizationId: session.organizationId!,
          kind: "split_settlement",
          title: `${member.displayName} settled on ${split.title}`,
          body: `Recorded ${(amountMinor / 100).toFixed(2)} ${split.currency}`,
          href: "/app/splits",
          sourceType: "expense_split",
          sourceId: split.id,
        },
      });

      return { settlement, split: updated };
    });

    return jsonOk(result);
  } catch (e) {
    if (e instanceof Error && e.message === "NOT_FOUND") {
      return jsonError("Split not found", 404);
    }
    if (e instanceof Error && e.message === "MEMBER") {
      return jsonError("Member not found", 404);
    }
    if (e instanceof Error && e.message === "OVER") {
      return jsonError("Amount exceeds remaining share", 400);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to settle");
  }
}
