import crypto from "crypto";
import Razorpay from "razorpay";

function resolveKeyId() {
  return (
    process.env.RAZORPAY_KEY_ID?.trim() ||
    process.env.NEXT_PUBLIC_RAZORPAY_KEY_ID?.trim() ||
    ""
  );
}

export function razorpayConfigured() {
  return Boolean(resolveKeyId() && process.env.RAZORPAY_KEY_SECRET?.trim());
}

export function getRazorpayKeyId() {
  const key = resolveKeyId();
  if (!key) {
    throw new Error(
      "RAZORPAY_KEY_ID or NEXT_PUBLIC_RAZORPAY_KEY_ID is not set",
    );
  }
  return key;
}

export function getRazorpayClient() {
  const key_id = resolveKeyId();
  const key_secret = process.env.RAZORPAY_KEY_SECRET?.trim();
  if (!key_id || !key_secret) {
    throw new Error(
      "Razorpay keys missing. Set NEXT_PUBLIC_RAZORPAY_KEY_ID (or RAZORPAY_KEY_ID) and RAZORPAY_KEY_SECRET.",
    );
  }
  return new Razorpay({ key_id, key_secret });
}

/** Verify Checkout success callback signature. */
export function verifyPaymentSignature(input: {
  orderId: string;
  paymentId: string;
  signature: string;
}) {
  const secret = process.env.RAZORPAY_KEY_SECRET?.trim();
  if (!secret) return false;
  const expected = crypto
    .createHmac("sha256", secret)
    .update(`${input.orderId}|${input.paymentId}`)
    .digest("hex");
  try {
    return crypto.timingSafeEqual(
      Buffer.from(expected),
      Buffer.from(input.signature),
    );
  } catch {
    return false;
  }
}

/** Verify Razorpay webhook body signature (X-Razorpay-Signature). */
export function verifyWebhookSignature(rawBody: string, signature: string) {
  const secret = process.env.RAZORPAY_WEBHOOK_SECRET?.trim();
  if (!secret) return false;
  const expected = crypto
    .createHmac("sha256", secret)
    .update(rawBody)
    .digest("hex");
  try {
    return crypto.timingSafeEqual(
      Buffer.from(expected),
      Buffer.from(signature),
    );
  } catch {
    return false;
  }
}
