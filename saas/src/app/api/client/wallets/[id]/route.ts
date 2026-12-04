import { z } from "zod";
import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const patchSchema = z.object({
  includeInTotal: z.boolean().optional(),
  isActive: z.boolean().optional(),
  notes: z.string().nullable().optional(),
  nickname: z.string().nullable().optional(),
});

export async function PATCH(
  req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  try {
    const session = await requireClient(req);
    const { id } = await params;
    const body = patchSchema.parse(await req.json());

    const existing = await prisma.wallet.findFirst({
      where: { id, organizationId: session.organizationId },
    });
    if (!existing) return jsonError("Wallet not found", 404);

    const wallet = await prisma.wallet.update({
      where: { id },
      data: body,
    });
    return jsonOk(wallet);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to update wallet", 500);
  }
}
