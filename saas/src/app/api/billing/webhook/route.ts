import {
  activatePaidSubscription,
  isBillingCycle,
  type BillingCycle,
} from "@/lib/billing";
import { jsonError, jsonOk } from "@/lib/api";
import { sendPaymentSuccessEmail } from "@/lib/email";
import { prisma } from "@/lib/prisma";
import { verifyWebhookSignature } from "@/lib/razorpay";

/**
 * Razorpay webhooks — enable payment.captured in the Dashboard.
 * Set RAZORPAY_WEBHOOK_SECRET from Account & Settings → Webhooks.
 */
export async function POST(req: Request) {
  try {
    const rawBody = await req.text();
    const signature = req.headers.get("x-razorpay-signature") ?? "";

    if (!process.env.RAZORPAY_WEBHOOK_SECRET?.trim()) {
      return jsonError("Webhook secret not configured", 503);
    }
    if (!verifyWebhookSignature(rawBody, signature)) {
      return jsonError("Invalid webhook signature", 400);
    }

    const event = JSON.parse(rawBody) as {
      event?: string;
      payload?: {
        payment?: {
          entity?: {
            id?: string;
            order_id?: string;
            status?: string;
          };
        };
      };
    };

    if (event.event !== "payment.captured") {
      return jsonOk({ ignored: true });
    }

    const payment = event.payload?.payment?.entity;
    const orderId = payment?.order_id;
    const paymentId = payment?.id;
    if (!orderId || !paymentId) {
      return jsonError("Missing payment payload", 400);
    }

    const paymentOrder = await prisma.paymentOrder.findUnique({
      where: { razorpayOrderId: orderId },
    });
    if (!paymentOrder) {
      return jsonOk({ ignored: true, reason: "unknown_order" });
    }
    if (paymentOrder.status === "paid") {
      return jsonOk({ ok: true, alreadyProcessed: true });
    }
    if (!isBillingCycle(paymentOrder.billingCycle)) {
      return jsonError("Invalid billing cycle on order", 500);
    }

    const { endsAt } = await activatePaidSubscription({
      organizationId: paymentOrder.organizationId,
      planId: paymentOrder.planId,
      billingCycle: paymentOrder.billingCycle as BillingCycle,
      paymentId,
      orderId,
    });

    await prisma.paymentOrder.update({
      where: { id: paymentOrder.id },
      data: {
        status: "paid",
        razorpayPaymentId: paymentId,
      },
    });

    const plan = await prisma.plan.findUnique({
      where: { id: paymentOrder.planId },
    });
    void sendPaymentSuccessEmail({
      organizationId: paymentOrder.organizationId,
      planName: plan?.name,
      billingCycle: paymentOrder.billingCycle,
      endsAt,
      amountLabel: `${(paymentOrder.amountMinor / 100).toFixed(2)} ${paymentOrder.currency}`,
      paymentId,
    });

    return jsonOk({ ok: true });
  } catch (e) {
    console.error("billing/webhook", e);
    return jsonError("Webhook processing failed", 500);
  }
}
