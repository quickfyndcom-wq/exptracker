import { z } from "zod";
import { hashPassword } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { verifyPasswordResetToken } from "@/lib/password-reset";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  token: z.string().min(20),
  password: z.string().min(6).max(72),
});

export async function POST(req: Request) {
  try {
    const body = schema.parse(await req.json());
    let email: string;
    try {
      email = await verifyPasswordResetToken(body.token);
    } catch {
      return jsonError("Reset link is invalid or expired", 400);
    }

    const user = await prisma.appUser.findFirst({
      where: { email, isActive: true },
    });
    if (!user) return jsonError("Account not found", 404);

    const passwordHash = await hashPassword(body.password);
    await prisma.appUser.update({
      where: { id: user.id },
      data: {
        passwordHash,
        mustResetPassword: false,
      },
    });

    await prisma.auditLog.create({
      data: {
        actorEmail: email,
        action: "client.password_reset",
        entityType: "AppUser",
        entityId: user.id,
      },
    });

    return jsonOk({ ok: true, message: "Password updated. You can sign in." });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Could not reset password", 500);
  }
}
