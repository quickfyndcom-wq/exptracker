import { z } from "zod";
import { randomBytes } from "crypto";
import { jsonError, jsonOk, slugify, zodMessage } from "@/lib/api";
import { prisma } from "@/lib/prisma";
import {
  hashPassword,
  createSessionToken,
  setClientSessionCookie,
} from "@/lib/auth";
import { sendWelcomeTrialEmail } from "@/lib/email";
import { ensureDefaultCategories } from "@/lib/org-defaults";

import { TRIAL_DAYS } from "@/lib/plans";

const schema = z.object({
  organizationName: z.string().min(2).max(120),
  name: z.string().min(2).max(80),
  email: z.string().email(),
  password: z.string().min(6).max(72),
  country: z.string().min(2).max(3).default("AE"),
});

function licenseKey() {
  const raw = randomBytes(8).toString("hex").toUpperCase();
  return `FT-${raw.slice(0, 4)}-${raw.slice(4, 8)}-${raw.slice(8, 12)}-${raw.slice(12)}`;
}

/** Public self-serve 7-day full-access trial signup. */
export async function POST(req: Request) {
  try {
    const body = schema.parse(await req.json());
    const email = body.email.toLowerCase().trim();

    const existingUser = await prisma.appUser.findFirst({
      where: { email },
    });
    if (existingUser) {
      return jsonError("An account with this email already exists. Sign in instead.", 409);
    }

    let trialPlan = await prisma.plan.findFirst({
      where: { OR: [{ code: "trial" }, { isTrial: true }] },
      orderBy: { createdAt: "asc" },
    });

    if (!trialPlan) {
      trialPlan = await prisma.plan.create({
        data: {
          code: "trial",
          name: "Trial",
          description: `${TRIAL_DAYS}-day full access, then Free (limited) or subscribe`,
          priceMonthly: 0,
          priceYearly: 0,
          currency: "AED",
          maxUsers: 1,
          maxDevices: 2,
          trialDays: TRIAL_DAYS,
          isTrial: true,
          featuresJson: JSON.stringify([
            "all_features",
            "ai",
            "remittances",
            "loans",
            "debt_hub",
            "splits",
            "reports",
            "cloud_sync",
            "trial",
          ]),
        },
      });
    } else if (trialPlan.trialDays !== TRIAL_DAYS) {
      trialPlan = await prisma.plan.update({
        where: { id: trialPlan.id },
        data: {
          trialDays: TRIAL_DAYS,
          isTrial: true,
          description: `${TRIAL_DAYS}-day full access, then Free (limited) or subscribe`,
        },
      });
    }

    let slug = slugify(body.organizationName);
    if (await prisma.organization.findUnique({ where: { slug } })) {
      slug = `${slug}-${randomBytes(2).toString("hex")}`;
    }

    const passwordHash = await hashPassword(body.password);
    const trialEndsAt = new Date(
      Date.now() + 1000 * 60 * 60 * 24 * TRIAL_DAYS,
    );

    const result = await prisma.$transaction(async (db) => {
      const org = await db.organization.create({
        data: {
          name: body.organizationName.trim(),
          slug,
          contactEmail: email,
          country: body.country.toUpperCase(),
          status: "TRIAL",
          notes: "Self-serve trial signup",
        },
      });

      const user = await db.appUser.create({
        data: {
          organizationId: org.id,
          name: body.name.trim(),
          email,
          role: "CLIENT_ADMIN",
          passwordHash,
          isActive: true,
          invitedAt: new Date(),
          lastLoginAt: new Date(),
        },
      });

      await db.subscription.create({
        data: {
          organizationId: org.id,
          planId: trialPlan!.id,
          status: "TRIALING",
          billingCycle: "monthly",
          trialEndsAt,
          endsAt: trialEndsAt,
        },
      });

      const license = await db.license.create({
        data: {
          key: licenseKey(),
          organizationId: org.id,
          userId: user.id,
          status: "ACTIVE",
          activatedAt: new Date(),
          expiresAt: trialEndsAt,
        },
      });

      await ensureDefaultCategories(db, org.id);

      await db.auditLog.create({
        data: {
          actorEmail: email,
          action: "public.trial_signup",
          entityType: "Organization",
          entityId: org.id,
          metaJson: JSON.stringify({ trialDays: TRIAL_DAYS }),
        },
      });

      return { org, user, license };
    });

    const token = await createSessionToken({
      kind: "client",
      sub: result.user.id,
      email: result.user.email,
      name: result.user.name,
      role: result.user.role,
      organizationId: result.org.id,
      organizationName: result.org.name,
    });
    await setClientSessionCookie(token);

    void sendWelcomeTrialEmail({
      to: result.user.email,
      name: result.user.name,
      organizationName: result.org.name,
      licenseKey: result.license.key,
      trialEndsAt,
      trialDays: TRIAL_DAYS,
    });

    return jsonOk(
      {
        organizationId: result.org.id,
        organizationName: result.org.name,
        email: result.user.email,
        name: result.user.name,
        trialDays: TRIAL_DAYS,
        trialEndsAt: trialEndsAt.toISOString(),
        licenseKey: result.license.key,
        priceAfterTrial: { amount: 29, currency: "AED", interval: "month" },
        token,
        redirectTo: "/app",
      },
      { status: 201 },
    );
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    console.error("trial-signup", e);
    return jsonError("Could not start trial. Please try again.", 500);
  }
}
