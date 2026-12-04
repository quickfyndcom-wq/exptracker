import { randomBytes } from "crypto";
import { z } from "zod";
import { jsonError, jsonOk, slugify, zodMessage } from "@/lib/api";
import {
  createSessionToken,
  hashPassword,
  setClientSessionCookie,
} from "@/lib/auth";
import {
  getPayablePlan,
  isBillingCycle,
  planPriceMajor,
  razorpayCharge,
} from "@/lib/billing";
import { sendAccountCreatedCheckoutEmail } from "@/lib/email";
import { ensureDefaultCategories } from "@/lib/org-defaults";
import { prisma } from "@/lib/prisma";
import {
  getRazorpayClient,
  getRazorpayKeyId,
  razorpayConfigured,
} from "@/lib/razorpay";

const schema = z.object({
  organizationName: z.string().min(2).max(120),
  name: z.string().min(2).max(80),
  email: z.string().email(),
  password: z.string().min(6).max(72),
  country: z.string().min(2).max(3).default("AE"),
  cycle: z.string().default("monthly"),
  planCode: z.string().default("starter"),
});

function licenseKey() {
  const raw = randomBytes(8).toString("hex").toUpperCase();
  return `FT-${raw.slice(0, 4)}-${raw.slice(4, 8)}-${raw.slice(8, 12)}-${raw.slice(12)}`;
}

/**
 * Public pay flow: create account + Razorpay order in one step.
 * Visitor fills details once, then Checkout opens — no separate login first.
 */
export async function POST(req: Request) {
  try {
    if (!razorpayConfigured()) {
      return jsonError(
        "Payments are not configured yet. Try again shortly.",
        503,
      );
    }

    const body = schema.parse(await req.json());
    if (!isBillingCycle(body.cycle)) {
      return jsonError("Invalid billing cycle");
    }

    const email = body.email.toLowerCase().trim();
    const existingUser = await prisma.appUser.findFirst({ where: { email } });
    if (existingUser) {
      return jsonError(
        "An account with this email already exists. Sign in, then open Billing to pay.",
        409,
      );
    }

    const paidPlan = await getPayablePlan(body.planCode);
    const charge = razorpayCharge(paidPlan, body.cycle);

    let trialPlan = await prisma.plan.findFirst({
      where: { OR: [{ code: "trial" }, { isTrial: true }] },
      orderBy: { createdAt: "asc" },
    });
    if (!trialPlan) {
      trialPlan = await prisma.plan.create({
        data: {
          code: "trial",
          name: "Trial",
          description: "Pending payment",
          priceMonthly: 0,
          priceYearly: 0,
          currency: "AED",
          maxUsers: 1,
          maxDevices: 2,
          trialDays: 1,
          isTrial: true,
          featuresJson: JSON.stringify(["trial"]),
        },
      });
    }

    let slug = slugify(body.organizationName);
    if (await prisma.organization.findUnique({ where: { slug } })) {
      slug = `${slug}-${randomBytes(2).toString("hex")}`;
    }

    const passwordHash = await hashPassword(body.password);
    const holdEndsAt = new Date(Date.now() + 1000 * 60 * 60 * 24);

    const result = await prisma.$transaction(async (db) => {
      const org = await db.organization.create({
        data: {
          name: body.organizationName.trim(),
          slug,
          contactEmail: email,
          country: body.country.toUpperCase(),
          status: "TRIAL",
          notes: `Checkout · ${body.cycle}`,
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
          billingCycle: body.cycle,
          trialEndsAt: holdEndsAt,
          endsAt: holdEndsAt,
        },
      });

      const license = await db.license.create({
        data: {
          key: licenseKey(),
          organizationId: org.id,
          userId: user.id,
          status: "ACTIVE",
          activatedAt: new Date(),
          expiresAt: holdEndsAt,
        },
      });

      await ensureDefaultCategories(db, org.id);

      await db.auditLog.create({
        data: {
          actorEmail: email,
          action: "public.checkout_signup",
          entityType: "Organization",
          entityId: org.id,
          metaJson: JSON.stringify({ cycle: body.cycle }),
        },
      });

      return { org, user, license };
    });

    const receipt = `ft_${randomBytes(6).toString("hex")}`;
    const razorpay = getRazorpayClient();
    const order = await razorpay.orders.create({
      amount: charge.amountMinor,
      currency: charge.currency,
      receipt,
      notes: {
        organizationId: result.org.id,
        planId: paidPlan.id,
        planCode: paidPlan.code,
        billingCycle: body.cycle,
        displayAmount: String(planPriceMajor(paidPlan, body.cycle)),
        displayCurrency: charge.displayCurrency,
      },
    });

    await prisma.paymentOrder.create({
      data: {
        organizationId: result.org.id,
        planId: paidPlan.id,
        billingCycle: body.cycle,
        amountMinor: charge.amountMinor,
        currency: charge.currency,
        status: "created",
        razorpayOrderId: order.id,
        receipt,
      },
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

    void sendAccountCreatedCheckoutEmail({
      to: result.user.email,
      name: result.user.name,
      organizationName: result.org.name,
      licenseKey: result.license.key,
    });

    return jsonOk(
      {
        keyId: getRazorpayKeyId(),
        orderId: order.id,
        amount: charge.amountMinor,
        currency: charge.currency,
        displayAmount: charge.displayMajor,
        displayCurrency: charge.displayCurrency,
        cycle: body.cycle,
        planName: paidPlan.name,
        prefill: {
          name: result.user.name,
          email: result.user.email,
        },
        organizationId: result.org.id,
        licenseKey: result.license.key,
        redirectTo: "/app/billing?paid=1",
      },
      { status: 201 },
    );
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    console.error("public/checkout", e);
    return jsonError(
      e instanceof Error ? e.message : "Could not start checkout",
      500,
    );
  }
}
