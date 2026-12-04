import { z } from "zod";
import { randomBytes } from "crypto";
import {
  generateTempPassword,
  hashPassword,
  requireAdmin,
} from "@/lib/auth";
import { jsonError, jsonOk, slugify, zodMessage } from "@/lib/api";
import { sendUserInviteEmail } from "@/lib/email";
import { ensureDefaultCategories } from "@/lib/org-defaults";
import { prisma } from "@/lib/prisma";

const createSchema = z.object({
  name: z.string().min(2),
  contactEmail: z.string().email(),
  contactPhone: z.string().optional(),
  country: z.string().default("AE"),
  planId: z.string().optional(),
  notes: z.string().optional(),
  status: z.enum(["ACTIVE", "SUSPENDED", "TRIAL", "CANCELLED"]).default("TRIAL"),
  trialDays: z.coerce.number().int().min(1).max(365).optional(),
  ownerName: z.string().min(2).max(80).optional(),
});

function makeLicenseKey() {
  return `FT-${randomBytes(4).toString("hex").toUpperCase()}-${randomBytes(4)
    .toString("hex")
    .toUpperCase()}`;
}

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
    console.error("admin/organizations GET", e);
    return jsonError(
      e instanceof Error ? e.message : "Failed to list organizations",
      500,
    );
  }
}

export async function POST(req: Request) {
  try {
    const session = await requireAdmin();
    const body = createSchema.parse(await req.json());
    const email = body.contactEmail.toLowerCase().trim();

    const existingUser = await prisma.appUser.findFirst({ where: { email } });
    if (existingUser) {
      return jsonError(
        "A user with this email already exists. Use Manage → invite, or a different email.",
        409,
      );
    }

    let slug = slugify(body.name);
    const exists = await prisma.organization.findUnique({ where: { slug } });
    if (exists) slug = `${slug}-${randomBytes(2).toString("hex")}`;

    const ownerName = body.ownerName?.trim() || body.name.trim();
    const tempPassword = generateTempPassword();
    const passwordHash = await hashPassword(tempPassword);
    const licenseKey = makeLicenseKey();

    // Avoid interactive $transaction — breaks on Supabase pgbouncer pooler.
    const org = await prisma.organization.create({
      data: {
        name: body.name,
        slug,
        contactEmail: email,
        contactPhone: body.contactPhone,
        country: body.country,
        status: body.status,
        notes: body.notes,
      },
    });

    try {
      await ensureDefaultCategories(prisma, org.id);

      if (body.planId) {
        const plan = await prisma.plan.findUnique({ where: { id: body.planId } });
        if (plan) {
          const isTrial = body.status === "TRIAL" || plan.isTrial;
          const days =
            body.trialDays ?? (plan.trialDays > 0 ? plan.trialDays : 14);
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

      const user = await prisma.appUser.create({
        data: {
          organizationId: org.id,
          email,
          name: ownerName,
          role: "CLIENT_ADMIN",
          passwordHash,
          isActive: true,
          mustResetPassword: true,
          invitedAt: new Date(),
        },
      });

      await prisma.license.create({
        data: {
          key: licenseKey,
          organizationId: org.id,
          userId: user.id,
          status: "ACTIVE",
          deviceLabel: "Owner device",
          expiresAt:
            body.status === "TRIAL"
              ? new Date(
                  Date.now() +
                    1000 * 60 * 60 * 24 * (body.trialDays ?? 14),
                )
              : new Date(Date.now() + 1000 * 60 * 60 * 24 * 365),
        },
      });

      await prisma.auditLog.create({
        data: {
          actorEmail: session.email,
          action: "organization.create",
          entityType: "Organization",
          entityId: org.id,
          metaJson: JSON.stringify({
            name: org.name,
            ownerEmail: email,
            licenseKey,
          }),
        },
      });

      let inviteEmailed = false;
      try {
        const emailResult = await sendUserInviteEmail({
          to: email,
          name: ownerName,
          organizationName: org.name,
          tempPassword,
          role: "CLIENT_ADMIN",
          licenseKey,
        });
        inviteEmailed = !("skipped" in emailResult && emailResult.skipped);
      } catch (mailErr) {
        console.error("invite email failed", mailErr);
      }

      return jsonOk(
        {
          ...org,
          owner: {
            id: user.id,
            email,
            name: ownerName,
            tempPassword,
            mustResetPassword: true,
          },
          licenseKey,
          inviteEmailed,
          loginUrl: "/app/login",
        },
        { status: 201 },
      );
    } catch (inner) {
      // Roll back org if user/license steps fail.
      await prisma.organization
        .delete({ where: { id: org.id } })
        .catch(() => undefined);
      throw inner;
    }
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    console.error("admin/organizations POST", e);
    return jsonError(
      e instanceof Error ? e.message : "Failed to create organization",
      500,
    );
  }
}
