import { randomBytes } from "crypto";
import { z } from "zod";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { requireClient } from "@/lib/auth";
import {
  getPayablePlan,
  isBillingCycle,
  planPriceMajor,
  razorpayCharge,
} from "@/lib/billing";
import { prisma } from "@/lib/prisma";
import {
  getRazorpayClient,
  getRazorpayKeyId,
  razorpayConfigured,
} from "@/lib/razorpay";

const schema = z.object({
  cycle: z.string().default("monthly"),
  planCode: z.string().default("starter"),
});

export async function POST(req: Request) {
  try {
    if (!razorpayConfigured()) {
      return jsonError(
        "Razorpay is not configured. Add RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET.",
        503,
      );
    }
    const session = await requireClient(req, { allowExpiredTrial: true });
    const body = schema.parse(await req.json());
    if (!isBillingCycle(body.cycle)) {
      return jsonError("Invalid billing cycle");
    }

    const plan = await getPayablePlan(body.planCode);
    const charge = razorpayCharge(plan, body.cycle);
    const receipt = `ft_${randomBytes(6).toString("hex")}`;

    const razorpay = getRazorpayClient();
    const order = await razorpay.orders.create({
      amount: charge.amountMinor,
      currency: charge.currency,
      receipt,
      notes: {
        organizationId: session.organizationId,
        planId: plan.id,
        planCode: plan.code,
        billingCycle: body.cycle,
        displayAmount: String(planPriceMajor(plan, body.cycle)),
        displayCurrency: charge.displayCurrency,
      },
    });

    await prisma.paymentOrder.create({
      data: {
        organizationId: session.organizationId,
        planId: plan.id,
        billingCycle: body.cycle,
        amountMinor: charge.amountMinor,
        currency: charge.currency,
        status: "created",
        razorpayOrderId: order.id,
        receipt,
      },
    });

    return jsonOk({
      keyId: getRazorpayKeyId(),
      orderId: order.id,
      amount: charge.amountMinor,
      currency: charge.currency,
      displayAmount: charge.displayMajor,
      displayCurrency: charge.displayCurrency,
      cycle: body.cycle,
      planName: plan.name,
      prefill: {
        name: session.name,
        email: session.email,
      },
      orgName: session.organizationName,
    });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Sign in to continue to payment", 401);
    }
    console.error("billing/create-order", e);
    return jsonError(
      e instanceof Error ? e.message : "Could not create payment order",
      500,
    );
  }
}
