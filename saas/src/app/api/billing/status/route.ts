import { jsonError, jsonOk } from "@/lib/api";
import { requireClient } from "@/lib/auth";
import {
  cycleLabel,
  planPriceMajor,
  type BillingCycle,
  BILLING_CYCLES,
} from "@/lib/billing";
import { prisma } from "@/lib/prisma";
import { razorpayConfigured } from "@/lib/razorpay";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req, { allowExpiredTrial: true });

    const [subscription, plans, recentPayments] = await Promise.all([
      prisma.subscription.findFirst({
        where: { organizationId: session.organizationId },
        include: { plan: true },
        orderBy: { createdAt: "desc" },
      }),
      prisma.plan.findMany({
        where: {
          isActive: true,
          code: { in: ["free", "trial", "starter", "pro", "business"] },
        },
        orderBy: { priceMonthly: "asc" },
      }),
      prisma.paymentOrder.findMany({
        where: { organizationId: session.organizationId },
        orderBy: { createdAt: "desc" },
        take: 5,
      }),
    ]);

    const paid = plans.filter((p) =>
      ["starter", "pro", "business"].includes(p.code),
    );
    const pricing = paid.flatMap((plan) =>
      BILLING_CYCLES.map((cycle) => ({
        planCode: plan.code,
        planName: plan.name,
        cycle,
        label: `${plan.name} · ${cycleLabel(cycle)}`,
        amount: planPriceMajor(plan, cycle as BillingCycle),
        currency: plan.currency,
        description: plan.description,
      })),
    );

    return jsonOk({
      razorpayReady: razorpayConfigured(),
      organizationStatus:
        (
          await prisma.organization.findUnique({
            where: { id: session.organizationId },
            select: { status: true },
          })
        )?.status ?? "UNKNOWN",
      trialDays: 7,
      plans: plans.map((p) => ({
        code: p.code,
        name: p.name,
        description: p.description,
        priceMonthly: p.priceMonthly,
        priceYearly: p.priceYearly,
        priceTwoYear: p.priceTwoYear,
        currency: p.currency,
        trialDays: p.trialDays,
        isTrial: p.isTrial,
        featuresJson: p.featuresJson,
        maxUsers: p.maxUsers,
        maxDevices: p.maxDevices,
      })),
      subscription: subscription
        ? {
            status: subscription.status,
            billingCycle: subscription.billingCycle,
            startsAt: subscription.startsAt,
            endsAt: subscription.endsAt,
            trialEndsAt: subscription.trialEndsAt,
            plan: {
              code: subscription.plan.code,
              name: subscription.plan.name,
              currency: subscription.plan.currency,
            },
          }
        : null,
      pricing,
      recentPayments: recentPayments.map((p) => ({
        id: p.id,
        status: p.status,
        billingCycle: p.billingCycle,
        amountMinor: p.amountMinor,
        currency: p.currency,
        razorpayOrderId: p.razorpayOrderId,
        razorpayPaymentId: p.razorpayPaymentId,
        createdAt: p.createdAt,
      })),
    });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Sign in required", 401);
    }
    console.error("billing/status", e);
    return jsonError("Could not load billing status", 500);
  }
}
