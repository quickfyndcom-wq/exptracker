import { z } from "zod";
import {
  generateTempPassword,
  hashPassword,
  requireClient,
} from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { sendUserInviteEmail } from "@/lib/email";
import { prisma } from "@/lib/prisma";

const createSchema = z.object({
  name: z.string().min(2),
  email: z.string().email(),
  role: z.enum(["CLIENT_ADMIN", "END_USER"]).default("END_USER"),
});

/** Invite a teammate into the signed-in organization (client admin). */
export async function POST(req: Request) {
  try {
    const session = await requireClient(req);
    if (session.role !== "CLIENT_ADMIN") {
      return jsonError("Only account admins can invite members", 403);
    }

    const body = createSchema.parse(await req.json());
    const email = body.email.toLowerCase().trim();

    const existingAnywhere = await prisma.appUser.findFirst({
      where: { email },
    });
    if (existingAnywhere) {
      return jsonError("That email already has a FinTrack account", 409);
    }

    const org = await prisma.organization.findUnique({
      where: { id: session.organizationId },
    });
    if (!org) return jsonError("Organization not found", 404);

    const tempPassword = generateTempPassword();
    const passwordHash = await hashPassword(tempPassword);

    const user = await prisma.appUser.create({
      data: {
        organizationId: org.id,
        name: body.name.trim(),
        email,
        role: body.role,
        passwordHash,
        isActive: true,
        mustResetPassword: true,
        invitedAt: new Date(),
      },
    });

    await prisma.auditLog.create({
      data: {
        actorEmail: session.email,
        action: "appuser.invite.client",
        entityType: "AppUser",
        entityId: user.id,
        metaJson: JSON.stringify({ organizationId: org.id, email }),
      },
    });

    void sendUserInviteEmail({
      to: user.email,
      name: user.name,
      organizationName: org.name,
      tempPassword,
      role: user.role,
    });

    return jsonOk(
      {
        id: user.id,
        name: user.name,
        email: user.email,
        role: user.role,
        tempPassword,
        loginUrl: "/app/login",
        emailed: true,
      },
      { status: 201 },
    );
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof Error && e.message === "TRIAL_EXPIRED") {
      return jsonError("Upgrade required to invite members", 402);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    console.error("client.invite", e);
    return jsonError("Could not send invite", 500);
  }
}
