import { z } from "zod";
import { jsonError, jsonOk, zodMessage } from "@/lib/api";
import { requireClient } from "@/lib/auth";
import {
  activatePaidSubscription,
  isBillingCycle,
  type BillingCycle,
} from "@/lib/billing";
import { sendPaymentSuccessEmail } from "@/lib/email";
import { prisma } from "@/lib/prisma";
import { verifyPaymentSignature } from "@/lib/razorpay";

const schema = z.object({
  razorpay_order_id: z.string().min(3),
  razorpay_payment_id: z.string().min(3),
  razorpay_signature: z.string().min(3),
});

export async function POST(req: Request) {
  try {
    const session = await requireClient(req, { allowExpiredTrial: true });
    const body = schema.parse(await req.json());

    const ok = verifyPaymentSignature({
      orderId: body.razorpay_order_id,
      paymentId: body.razorpay_payment_id,
      signature: body.razorpay_signature,
    });
    if (!ok) return jsonError("Invalid payment signature", 400);

    const paymentOrder = await prisma.paymentOrder.findUnique({
      where: { razorpayOrderId: body.razorpay_order_id },
    });
    if (!paymentOrder) return jsonError("Order not found", 404);
    if (paymentOrder.organizationId !== session.organizationId) {
      return jsonError("Order does not belong to this account", 403);
    }

    if (paymentOrder.status === "paid") {
      return jsonOk({
        ok: true,
        alreadyProcessed: true,
        message: "Payment already confirmed",
      });
    }

    if (!isBillingCycle(paymentOrder.billingCycle)) {
      return jsonError("Invalid order billing cycle", 500);
    }

    const { endsAt } = await activatePaidSubscription({
      organizationId: session.organizationId,
      planId: paymentOrder.planId,
      billingCycle: paymentOrder.billingCycle as BillingCycle,
      paymentId: body.razorpay_payment_id,
      orderId: body.razorpay_order_id,
    });

    await prisma.paymentOrder.update({
      where: { id: paymentOrder.id },
      data: {
        status: "paid",
        razorpayPaymentId: body.razorpay_payment_id,
        razorpaySignature: body.razorpay_signature,
      },
    });

    const plan = await prisma.plan.findUnique({
      where: { id: paymentOrder.planId },
    });
    void sendPaymentSuccessEmail({
      organizationId: session.organizationId,
      to: session.email,
      name: session.name,
      planName: plan?.name,
      billingCycle: paymentOrder.billingCycle,
      endsAt,
      amountLabel: `${(paymentOrder.amountMinor / 100).toFixed(2)} ${paymentOrder.currency}`,
      paymentId: body.razorpay_payment_id,
    });

    return jsonOk({
      ok: true,
      message: "Payment successful. Subscription activated.",
      endsAt: endsAt.toISOString(),
      redirectTo: "/app/billing?paid=1",
    });
  } catch (e) {
    if (e instanceof z.ZodError) return jsonError(zodMessage(e));
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Sign in required", 401);
    }
    console.error("billing/verify", e);
    return jsonError("Could not verify payment", 500);
  }
}
