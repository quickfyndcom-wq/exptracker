import { z } from "zod";
import { randomBytes } from "crypto";
import { requireAdmin } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { sendLicenseIssuedEmail } from "@/lib/email";
import { prisma } from "@/lib/prisma";

function makeKey() {
  return `FT-${randomBytes(4).toString("hex").toUpperCase()}-${randomBytes(4)
    .toString("hex")
    .toUpperCase()}`;
}

const createSchema = z.object({
  organizationId: z.string().min(1),
  userId: z.string().optional(),
  deviceLabel: z.string().optional(),
  daysValid: z.number().int().min(1).default(30),
});

export async function GET() {
  try {
    await requireAdmin();
    const licenses = await prisma.license.findMany({
      orderBy: { createdAt: "desc" },
      include: {
        organization: true,
        user: true,
      },
    });
    return jsonOk(licenses);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list licenses", 500);
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireAdmin();
    const body = createSchema.parse(await req.json());
    const license = await prisma.license.create({
      data: {
        key: makeKey(),
        organizationId: body.organizationId,
        userId: body.userId,
        deviceLabel: body.deviceLabel,
        status: "ACTIVE",
        expiresAt: new Date(Date.now() + body.daysValid * 24 * 60 * 60 * 1000),
      },
    });
    await prisma.auditLog.create({
      data: {
        actorEmail: session.email,
        action: "license.create",
        entityType: "License",
        entityId: license.id,
        metaJson: JSON.stringify({ key: license.key }),
      },
    });
    void sendLicenseIssuedEmail({
      organizationId: body.organizationId,
      licenseKey: license.key,
      expiresAt: license.expiresAt,
      deviceLabel: license.deviceLabel,
    });
    return jsonOk(license, { status: 201 });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to create license", 500);
  }
}
