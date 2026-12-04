import { z } from "zod";
import {
  hashPassword,
  requireClient,
  verifyPassword,
} from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  currentPassword: z.string().min(1).optional(),
  newPassword: z.string().min(6).max(72),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req, { allowExpiredTrial: true });
    const body = schema.parse(await req.json());
    const user = await prisma.appUser.findUnique({ where: { id: session.sub } });
    if (!user || !user.isActive) return jsonError("Account not found", 404);

    if (user.passwordHash) {
      if (!body.currentPassword) {
        return jsonError("Current password is required", 400);
      }
      const ok = await verifyPassword(body.currentPassword, user.passwordHash);
      if (!ok) return jsonError("Current password is incorrect", 401);
    }

    const passwordHash = await hashPassword(body.newPassword);
    await prisma.appUser.update({
      where: { id: user.id },
      data: {
        passwordHash,
        mustResetPassword: false,
      },
    });

    return jsonOk({ ok: true, message: "Password updated" });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Could not change password", 500);
  }
}
