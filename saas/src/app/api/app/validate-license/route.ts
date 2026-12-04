import { z } from "zod";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const schema = z.object({
  licenseKey: z.string().min(8),
  deviceId: z.string().min(3).optional(),
  deviceLabel: z.string().optional(),
});

/** Mobile app calls this to check subscription access. */
export async function POST(req: Request) {
  try {
    const body = schema.parse(await req.json());
    const license = await prisma.license.findUnique({
      where: { key: body.licenseKey },
      include: {
        organization: {
          include: {
            subscriptions: {
              where: { status: { in: ["ACTIVE", "TRIALING"] } },
              include: { plan: true },
              orderBy: { createdAt: "desc" },
              take: 1,
            },
          },
        },
        user: true,
      },
    });

    if (!license) return jsonError("Invalid license key", 404);
    if (license.status !== "ACTIVE") return jsonError("License is not active", 403);
    if (license.expiresAt && license.expiresAt < new Date()) {
      await prisma.license.update({
        where: { id: license.id },
        data: { status: "EXPIRED" },
      });
      return jsonError("License expired", 403);
    }

    const org = license.organization;
    if (org.status === "SUSPENDED" || org.status === "CANCELLED") {
      return jsonError("Organization access suspended", 403);
    }

    const sub = org.subscriptions[0];
    if (!sub) return jsonError("No active subscription", 403);

    await prisma.license.update({
      where: { id: license.id },
      data: {
        lastSeenAt: new Date(),
        deviceId: body.deviceId ?? license.deviceId,
        deviceLabel: body.deviceLabel ?? license.deviceLabel,
        activatedAt: license.activatedAt ?? new Date(),
      },
    });

    return jsonOk({
      valid: true,
      organization: {
        id: org.id,
        name: org.name,
        status: org.status,
      },
      plan: {
        code: sub.plan.code,
        name: sub.plan.name,
        features: JSON.parse(sub.plan.featuresJson || "[]"),
        maxUsers: sub.plan.maxUsers,
        maxDevices: sub.plan.maxDevices,
      },
      user: license.user
        ? { id: license.user.id, name: license.user.name, email: license.user.email }
        : null,
      expiresAt: license.expiresAt,
    });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Validation failed", 500);
  }
}
