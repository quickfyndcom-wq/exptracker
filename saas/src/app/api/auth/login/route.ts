import { z } from "zod";
import { loginAdmin } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const bodySchema = z.object({
  email: z.string().email(),
  password: z.string().min(6),
});

export async function POST(req: Request) {
  try {
    const body = bodySchema.parse(await req.json());
    const user = await loginAdmin(body.email, body.password);
    if (!user) return jsonError("Invalid email or password", 401);

    await prisma.auditLog.create({
      data: {
        actorEmail: user.email,
        action: "admin.login",
        entityType: "AdminUser",
        entityId: user.id,
      },
    });

    return jsonOk({
      id: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
    });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Login failed", 500);
  }
}
