import { z } from "zod";
import { requireAdmin } from "@/lib/auth";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";

const patchSchema = z.object({
  name: z.string().min(2).optional(),
  contactEmail: z.string().email().optional(),
  contactPhone: z.string().nullable().optional(),
  country: z.string().optional(),
  status: z.enum(["ACTIVE", "SUSPENDED", "TRIAL", "CANCELLED"]).optional(),
  notes: z.string().nullable().optional(),
});

export async function GET(
  _req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  try {
    await requireAdmin();
    const { id } = await params;
    const org = await prisma.organization.findUnique({
      where: { id },
      include: {
        users: true,
        licenses: true,
        subscriptions: { include: { plan: true }, orderBy: { createdAt: "desc" } },
      },
    });
    if (!org) return jsonError("Not found", 404);
    return jsonOk(org);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to load organization", 500);
  }
}

export async function PATCH(
  req: Request,
  { params }: { params: Promise<{ id: string }> },
) {
  try {
    const session = await requireAdmin();
    const { id } = await params;
    const body = patchSchema.parse(await req.json());
    const org = await prisma.organization.update({
      where: { id },
      data: body,
    });
    await prisma.auditLog.create({
      data: {
        actorEmail: session.email,
        action: "organization.update",
        entityType: "Organization",
        entityId: org.id,
        metaJson: JSON.stringify(body),
      },
    });
    return jsonOk(org);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to update organization", 500);
  }
}
