import { z } from "zod";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { sendPasswordResetEmail } from "@/lib/email";
import { createPasswordResetToken } from "@/lib/password-reset";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  email: z.string().email(),
});

function appUrl() {
  const explicit = process.env.NEXT_PUBLIC_APP_URL?.trim();
  if (explicit) return explicit.replace(/\/$/, "");
  const vercel = process.env.VERCEL_URL?.trim();
  if (vercel) return `https://${vercel.replace(/^https?:\/\//, "")}`;
  return "http://localhost:3000";
}

export async function POST(req: Request) {
  try {
    const body = schema.parse(await req.json());
    const email = body.email.toLowerCase().trim();
    const user = await prisma.appUser.findFirst({
      where: { email, isActive: true },
    });

    // Always return ok to avoid email enumeration.
    if (!user || !user.passwordHash) {
      return jsonOk({
        ok: true,
        message: "If that email exists, a reset link was sent.",
      });
    }

    const token = await createPasswordResetToken(email);
    const resetUrl = `${appUrl()}/app/reset-password?token=${encodeURIComponent(token)}`;
    await sendPasswordResetEmail({
      to: email,
      name: user.name,
      resetUrl,
    });

    return jsonOk({
      ok: true,
      message: "If that email exists, a reset link was sent.",
    });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    console.error("forgot-password", e);
    return jsonError("Could not start password reset", 500);
  }
}
