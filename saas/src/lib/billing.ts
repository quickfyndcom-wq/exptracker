import type { Plan } from "@prisma/client";
import { prisma } from "@/lib/prisma";

export const BILLING_CYCLES = ["monthly", "yearly", "two_year"] as const;
export type BillingCycle = (typeof BILLING_CYCLES)[number];

export function isBillingCycle(value: string): value is BillingCycle {
  return (BILLING_CYCLES as readonly string[]).includes(value);
}

export function cycleLabel(cycle: BillingCycle) {
  switch (cycle) {
    case "monthly":
      return "Monthly";
    case "yearly":
      return "Yearly";
    case "two_year":
      return "2 years";
  }
}

export function cycleDays(cycle: BillingCycle) {
  switch (cycle) {
    case "monthly":
      return 30;
    case "yearly":
      return 365;
    case "two_year":
      return 730;
  }
}

/** Major-unit price for a plan + cycle (before Razorpay conversion). */
export function planPriceMajor(plan: Plan, cycle: BillingCycle) {
  if (cycle === "monthly") return plan.priceMonthly;
  if (cycle === "yearly") return plan.priceYearly;
  return plan.priceTwoYear > 0
    ? plan.priceTwoYear
    : Math.round(plan.priceMonthly * 24 * 0.75 * 100) / 100;
}

/**
 * Amount + currency for Razorpay Orders API.
 * Amount is in the smallest currency unit (fils / paise).
 *
 * India test accounts usually require INR — set RAZORPAY_CURRENCY=INR
 * and optionally RAZORPAY_AED_TO_INR (default 22.5) when plans are in AED.
 */
export function razorpayCharge(plan: Plan, cycle: BillingCycle) {
  const major = planPriceMajor(plan, cycle);
  if (major <= 0) {
    throw new Error("Selected plan/cycle is not payable");
  }

  const force = process.env.RAZORPAY_CURRENCY?.trim().toUpperCase();
  const planCurrency = (plan.currency || "AED").toUpperCase();
  const currency = force || planCurrency;
  let chargeMajor = major;

  if (
    force === "INR" &&
    planCurrency === "AED" &&
    process.env.RAZORPAY_AED_TO_INR
  ) {
    const rate = Number(process.env.RAZORPAY_AED_TO_INR) || 22.5;
    chargeMajor = Math.round(major * rate * 100) / 100;
  } else if (force === "INR" && planCurrency === "AED") {
    const rate = 22.5;
    chargeMajor = Math.round(major * rate * 100) / 100;
  }

  const amountMinor = Math.round(chargeMajor * 100);
  if (amountMinor < 100) {
    throw new Error("Charge amount too small for Razorpay");
  }

  return {
    amountMinor,
    currency,
    displayMajor: major,
    displayCurrency: planCurrency,
  };
}

export async function getPayablePlan(code = "starter") {
  const allowed = new Set(["starter", "pro", "business"]);
  if (!allowed.has(code)) {
    throw new Error(`Plan "${code}" is not payable`);
  }
  const plan = await prisma.plan.findFirst({
    where: { code, isActive: true, isTrial: false },
  });
  if (!plan) {
    throw new Error(`Plan "${code}" not found`);
  }
  return plan;
}

/** Activate / extend paid subscription after a captured Razorpay payment. */
export async function activatePaidSubscription(input: {
  organizationId: string;
  planId: string;
  billingCycle: BillingCycle;
  paymentId: string;
  orderId: string;
}) {
  const days = cycleDays(input.billingCycle);
  const startsAt = new Date();
  const endsAt = new Date(Date.now() + 1000 * 60 * 60 * 24 * days);

  await prisma.$transaction(async (db) => {
    await db.paymentOrder.updateMany({
      where: {
        organizationId: input.organizationId,
        razorpayOrderId: input.orderId,
        status: { not: "paid" },
      },
      data: {
        status: "paid",
        razorpayPaymentId: input.paymentId,
      },
    });

    const existing = await db.subscription.findFirst({
      where: { organizationId: input.organizationId },
      orderBy: { createdAt: "desc" },
    });

    if (existing) {
      await db.subscription.update({
        where: { id: existing.id },
        data: {
          planId: input.planId,
          status: "ACTIVE",
          billingCycle: input.billingCycle,
          startsAt,
          endsAt,
          trialEndsAt: null,
        },
      });
    } else {
      await db.subscription.create({
        data: {
          organizationId: input.organizationId,
          planId: input.planId,
          status: "ACTIVE",
          billingCycle: input.billingCycle,
          startsAt,
          endsAt,
        },
      });
    }

    await db.organization.update({
      where: { id: input.organizationId },
      data: { status: "ACTIVE" },
    });

    await db.license.updateMany({
      where: {
        organizationId: input.organizationId,
        status: "ACTIVE",
      },
      data: { expiresAt: endsAt },
    });

    await db.auditLog.create({
      data: {
        action: "billing.payment_captured",
        entityType: "Organization",
        entityId: input.organizationId,
        metaJson: JSON.stringify({
          planId: input.planId,
          billingCycle: input.billingCycle,
          razorpayOrderId: input.orderId,
          razorpayPaymentId: input.paymentId,
          endsAt: endsAt.toISOString(),
        }),
      },
    });
  });

  return { startsAt, endsAt };
}
