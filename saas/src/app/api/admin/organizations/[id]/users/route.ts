import { z } from "zod";
import {
  generateTempPassword,
  hashPassword,
  requireAdmin,
} from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { sendUserInviteEmail } from "@/lib/email";
import { prisma } from "@/lib/prisma";

const createSchema = z.object({
  name: z.string().min(2),
  email: z.string().email(),
  role: z.enum(["CLIENT_ADMIN", "END_USER"]).default("CLIENT_ADMIN"),
  password: z.string().min(6).optional(),
});

export async function GET(
  _req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  try {
    await requireAdmin();
    const { id } = await params;
    const users = await prisma.appUser.findMany({
      where: { organizationId: id },
      orderBy: { createdAt: "desc" },
      select: {
        id: true,
        name: true,
        email: true,
        role: true,
        isActive: true,
        invitedAt: true,
        lastLoginAt: true,
        createdAt: true,
        passwordHash: true,
      },
    });
    return jsonOk(
      users.map(({ passwordHash, ...u }) => ({
        ...u,
        hasPassword: Boolean(passwordHash),
      })),
    );
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list users", 500);
  }
}

export async function POST(
  req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  try {
    const session = await requireAdmin();
    const { id } = await params;
    const body = createSchema.parse(await req.json());

    const org = await prisma.organization.findUnique({ where: { id } });
    if (!org) return jsonError("Organization not found", 404);

    const email = body.email.toLowerCase();
    const existing = await prisma.appUser.findUnique({
      where: {
        organizationId_email: { organizationId: id, email },
      },
    });
    if (existing) return jsonError("User already exists for this client", 409);

    const tempPassword = body.password ?? generateTempPassword();
    const passwordHash = await hashPassword(tempPassword);

    const user = await prisma.appUser.create({
      data: {
        organizationId: id,
        name: body.name,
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
        action: "appuser.invite",
        entityType: "AppUser",
        entityId: user.id,
        metaJson: JSON.stringify({ organizationId: id, email }),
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
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to invite user", 500);
  }
}
