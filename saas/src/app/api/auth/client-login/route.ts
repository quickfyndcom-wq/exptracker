import { z } from "zod";
import { loginClient } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const bodySchema = z
  .object({
    email: z.string().min(1).optional(),
    emailOrUsername: z.string().min(1).optional(),
    password: z.string().min(6),
  })
  .refine((b) => Boolean(b.emailOrUsername?.trim() || b.email?.trim()), {
    message: "Email or username is required",
  });

export async function POST(req: Request) {
  try {
    const body = bodySchema.parse(await req.json());
    const identifier = (body.emailOrUsername || body.email || "").trim();
    const result = await loginClient(identifier, body.password);
    if (!result) return jsonError("Invalid email/username or password", 401);
    const { user, token } = result;

    await prisma.auditLog.create({
      data: {
        actorEmail: user.email,
        action: "client.login",
        entityType: "AppUser",
        entityId: user.id,
      },
    });

    return jsonOk({
      id: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
      organizationId: user.organizationId,
      organizationName: user.organization.name,
      mustResetPassword: user.mustResetPassword,
      kind: "client",
      token,
      redirectTo: user.mustResetPassword ? "/app/account?reset=1" : "/app",
    });
  } catch (e) {
    if (e instanceof Error && e.message === "ORG_SUSPENDED") {
      return jsonError("Organization access is suspended", 403);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Login failed", 500);
  }
}
