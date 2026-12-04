import { z } from "zod";
import { requireAdmin } from "@/lib/auth";
import { jsonError, jsonOk, slugify, zodMessage } from "@/lib/api";
import { ensureDefaultCategories } from "@/lib/org-defaults";
import { prisma } from "@/lib/prisma";
import { randomBytes } from "crypto";

const createSchema = z.object({
  name: z.string().min(2),
  contactEmail: z.string().email(),
  contactPhone: z.string().optional(),
  country: z.string().default("AE"),
  planId: z.string().optional(),
  notes: z.string().optional(),
  status: z.enum(["ACTIVE", "SUSPENDED", "TRIAL", "CANCELLED"]).default("TRIAL"),
  trialDays: z.number().int().min(1).max(365).optional(),
});

export async function GET() {
  try {
    await requireAdmin();
    const orgs = await prisma.organization.findMany({
      orderBy: { createdAt: "desc" },
      include: {
        subscriptions: {
          include: { plan: true },
          orderBy: { createdAt: "desc" },
          take: 1,
        },
        _count: { select: { users: true, licenses: true } },
      },
    });
    return jsonOk(orgs);
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to list organizations", 500);
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireAdmin();
    const body = createSchema.parse(await req.json());
    let slug = slugify(body.name);
    const exists = await prisma.organization.findUnique({ where: { slug } });
    if (exists) slug = `${slug}-${randomBytes(2).toString("hex")}`;

    const org = await prisma.organization.create({
      data: {
        name: body.name,
        slug,
        contactEmail: body.contactEmail,
        contactPhone: body.contactPhone,
        country: body.country,
        status: body.status,
        notes: body.notes,
      },
    });

    await ensureDefaultCategories(prisma, org.id);

    if (body.planId) {
      const plan = await prisma.plan.findUnique({ where: { id: body.planId } });
      if (plan) {
        const isTrial = body.status === "TRIAL" || plan.isTrial;
        const days =
          body.trialDays ??
          (plan.trialDays > 0 ? plan.trialDays : 14);
        await prisma.subscription.create({
          data: {
            organizationId: org.id,
            planId: plan.id,
            status: isTrial ? "TRIALING" : "ACTIVE",
            billingCycle: "monthly",
            trialEndsAt: isTrial
              ? new Date(Date.now() + 1000 * 60 * 60 * 24 * days)
              : null,
            endsAt: new Date(
              Date.now() + 1000 * 60 * 60 * 24 * (isTrial ? days : 30),
            ),
          },
        });
        if (isTrial && org.status !== "TRIAL") {
          await prisma.organization.update({
            where: { id: org.id },
            data: { status: "TRIAL" },
          });
        }
      }
    }

    await prisma.auditLog.create({
      data: {
        actorEmail: session.email,
        action: "organization.create",
        entityType: "Organization",
        entityId: org.id,
        metaJson: JSON.stringify({ name: org.name }),
      },
    });

    return jsonOk(org, { status: 201 });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    return jsonError("Failed to create organization", 500);
  }
}
