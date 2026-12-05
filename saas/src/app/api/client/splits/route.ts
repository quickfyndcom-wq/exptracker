import { randomBytes } from "crypto";
import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { toMinor } from "@/lib/money";
import { sendSplitInviteEmail } from "@/lib/email";

const memberSchema = z.object({
  displayName: z.string().min(1),
  email: z.string().email().optional().or(z.literal("")),
  phone: z.string().optional(),
  share: z.number().nonnegative().optional(),
  role: z.enum(["payer", "member"]).default("member"),
});

const createSchema = z.object({
  title: z.string().min(1),
  total: z.number().positive(),
  currency: z.string().default("AED"),
  splitMode: z.enum(["equal", "custom"]).default("equal"),
  notes: z.string().optional(),
  createdByName: z.string().optional(),
  members: z.array(memberSchema).min(2),
  notify: z.boolean().default(true),
});

function inviteCode() {
  return randomBytes(5).toString("hex");
}

function appBase() {
  const explicit = process.env.NEXT_PUBLIC_APP_URL?.trim();
  if (explicit) return explicit.replace(/\/$/, "");
  return "https://www.fintrack.site";
}

function allocateShares(
  totalMinor: number,
  members: z.infer<typeof memberSchema>[],
  mode: "equal" | "custom",
) {
  if (mode === "custom") {
    const shares = members.map((m) =>
      m.share != null ? toMinor(m.share) : 0,
    );
    const sum = shares.reduce((a, b) => a + b, 0);
    if (sum !== totalMinor) {
      throw new Error("CUSTOM_SUM");
    }
    return shares;
  }
  const n = members.length;
  const base = Math.floor(totalMinor / n);
  let rem = totalMinor - base * n;
  return members.map(() => {
    const extra = rem > 0 ? 1 : 0;
    if (rem > 0) rem -= 1;
    return base + extra;
  });
}

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const rows = await prisma.expenseSplit.findMany({
      where: {
        organizationId: session.organizationId,
        status: { not: "deleted" },
      },
      include: { members: true, settlements: { orderBy: { paidAt: "desc" }, take: 5 } },
      orderBy: { createdAt: "desc" },
    });
    return jsonOk(rows);
  } catch (e) {
    return clientCatch(e, "Failed to list splits");
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    const body = createSchema.parse(await req.json());
    const totalMinor = toMinor(body.total);
    let shares: number[];
    try {
      shares = allocateShares(totalMinor, body.members, body.splitMode);
    } catch {
      return jsonError(
        "Custom shares must add up exactly to the total amount",
        400,
      );
    }

    const code = inviteCode();
    const hostName = body.createdByName?.trim() || "FinTrack user";

    const split = await prisma.expenseSplit.create({
      data: {
        organizationId: session.organizationId,
        createdByName: hostName,
        createdByEmail: session.email ?? null,
        title: body.title.trim(),
        totalMinor,
        currency: body.currency.toUpperCase(),
        splitMode: body.splitMode,
        inviteCode: code,
        notes: body.notes?.trim() || null,
        members: {
          create: body.members.map((m, i) => ({
            displayName: m.displayName.trim(),
            email: m.email?.trim() || null,
            phone: m.phone?.trim() || null,
            shareMinor: shares[i],
            paidMinor: m.role === "payer" ? shares[i] : 0,
            role: m.role,
            status: m.role === "payer" ? "settled" : "owing",
          })),
        },
      },
      include: { members: true },
    });

    const inviteUrl = `${appBase()}/split/${code}`;
    const downloadUrl = `${appBase()}/downloads/fintrack.apk`;

    if (body.notify) {
      for (const m of split.members) {
        if (!m.email || m.role === "payer") continue;
        const shareLabel = new Intl.NumberFormat("en-AE", {
          style: "currency",
          currency: split.currency,
        }).format(m.shareMinor / 100);
        await sendSplitInviteEmail({
          to: m.email,
          memberName: m.displayName,
          hostName,
          title: split.title,
          shareLabel,
          inviteUrl,
          downloadUrl,
        });
        await prisma.splitMember.update({
          where: { id: m.id },
          data: { notifiedAt: new Date() },
        });
      }

      await prisma.appNotification.create({
        data: {
          organizationId: session.organizationId,
          kind: "split_created",
          title: `Split created · ${split.title}`,
          body: `Invite link ready. ${split.members.length} people · share ${inviteUrl}`,
          href: `/app/splits`,
          sourceType: "expense_split",
          sourceId: split.id,
        },
      });
    }

    return jsonOk(
      { ...split, inviteUrl, downloadUrl },
      { status: 201 },
    );
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return clientCatch(e, "Failed to create split");
  }
}

export async function DELETE(req: Request) {
  try {
    const session = await requireClient(req);
    const id = new URL(req.url).searchParams.get("id");
    if (!id) return jsonError("Split id required");
    const row = await prisma.expenseSplit.findFirst({
      where: { id, organizationId: session.organizationId },
    });
    if (!row) return jsonError("Split not found", 404);
    await prisma.expenseSplit.update({
      where: { id },
      data: { status: "deleted" },
    });
    return jsonOk({ ok: true });
  } catch (e) {
    return clientCatch(e, "Failed to delete split");
  }
}
