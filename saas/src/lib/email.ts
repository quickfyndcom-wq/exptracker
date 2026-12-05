import { Resend } from "resend";
import { prisma } from "./prisma";

function resendClient() {
  const key = process.env.RESEND_API_KEY?.trim();
  if (!key) return null;
  return new Resend(key);
}

export function emailConfigured() {
  return Boolean(process.env.RESEND_API_KEY?.trim());
}

function fromAddress() {
  return (
    process.env.RESEND_FROM?.trim() ||
    "FinTrack <onboarding@resend.dev>"
  );
}

function appUrl() {
  const explicit = process.env.NEXT_PUBLIC_APP_URL?.trim();
  if (explicit) return explicit.replace(/\/$/, "");
  const vercel = process.env.VERCEL_URL?.trim();
  if (vercel) return `https://${vercel.replace(/^https?:\/\//, "")}`;
  return "https://www.fintrack.site";
}

function layout(title: string, bodyHtml: string) {
  return `<!DOCTYPE html>
<html>
<body style="margin:0;padding:0;background:#F3F0F8;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif;">
  <table width="100%" cellpadding="0" cellspacing="0" style="padding:32px 16px;">
    <tr><td align="center">
      <table width="560" cellpadding="0" cellspacing="0" style="background:#ffffff;border-radius:20px;padding:28px 28px 24px;border:1px solid #E8E2F2;">
        <tr><td>
          <p style="margin:0 0 4px;font-size:12px;font-weight:800;letter-spacing:0.12em;text-transform:uppercase;color:#7C6CF0;">FinTrack</p>
          <h1 style="margin:0 0 16px;font-size:22px;line-height:1.25;color:#1A1523;">${title}</h1>
          <div style="font-size:15px;line-height:1.55;color:#3F3A4A;">${bodyHtml}</div>
          <p style="margin:24px 0 0;font-size:12px;color:#8B8499;">You’re receiving this because you have a FinTrack account.</p>
        </td></tr>
      </table>
    </td></tr>
  </table>
</body>
</html>`;
}

export type SendEmailInput = {
  to: string | string[];
  subject: string;
  title: string;
  htmlBody: string;
  text?: string;
  idempotencyKey?: string;
};

/** Low-level send — never throws; logs failures. */
export async function sendEmail(input: SendEmailInput) {
  const client = resendClient();
  if (!client) {
    console.warn("[email] RESEND_API_KEY missing — skip", input.subject);
    return { skipped: true as const };
  }

  const to = (Array.isArray(input.to) ? input.to : [input.to])
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
  if (to.length === 0) {
    console.warn("[email] no recipients — skip", input.subject);
    return { skipped: true as const };
  }

  try {
    const { data, error } = await client.emails.send({
      from: fromAddress(),
      to,
      subject: input.subject,
      html: layout(input.title, input.htmlBody),
      text: input.text,
      ...(input.idempotencyKey
        ? { headers: { "Idempotency-Key": input.idempotencyKey } }
        : {}),
    });
    if (error) {
      console.error("[email] Resend error", error);
      return { ok: false as const, error };
    }
    return { ok: true as const, id: data?.id };
  } catch (e) {
    console.error("[email] send failed", e);
    return { ok: false as const, error: e };
  }
}

/** Resolve every email that should get org notifications. */
export async function orgNotificationEmails(organizationId: string) {
  const org = await prisma.organization.findUnique({
    where: { id: organizationId },
    select: {
      contactEmail: true,
      users: {
        where: { isActive: true },
        select: { email: true },
      },
    },
  });
  if (!org) return [] as string[];
  const set = new Set<string>();
  if (org.contactEmail) set.add(org.contactEmail.toLowerCase());
  for (const u of org.users) set.add(u.email.toLowerCase());
  return [...set];
}

export async function notifyOrganization(input: {
  organizationId: string;
  subject: string;
  title: string;
  htmlBody: string;
  text?: string;
  idempotencyKey?: string;
  /** Extra recipients (e.g. just-created user before flush). */
  alsoTo?: string[];
}) {
  const emails = await orgNotificationEmails(input.organizationId);
  const also = (input.alsoTo ?? []).map((e) => e.toLowerCase());
  const to = [...new Set([...emails, ...also])];
  return sendEmail({
    to,
    subject: input.subject,
    title: input.title,
    htmlBody: input.htmlBody,
    text: input.text,
    idempotencyKey: input.idempotencyKey,
  });
}

export async function sendWelcomeTrialEmail(input: {
  to: string;
  name: string;
  organizationName: string;
  licenseKey: string;
  trialEndsAt: Date;
  trialDays: number;
}) {
  const url = appUrl();
  return sendEmail({
    to: input.to,
    subject: `Welcome to FinTrack — your ${input.trialDays}-day trial`,
    title: `Welcome, ${input.name.split(" ")[0] || "there"}`,
    htmlBody: `
      <p>Your <strong>${input.organizationName}</strong> FinTrack trial is live.</p>
      <p><strong>Trial ends:</strong> ${input.trialEndsAt.toUTCString()}</p>
      <p style="margin:18px 0 8px;"><strong>Mobile license key</strong></p>
      <p style="font-family:ui-monospace,monospace;background:#F3F0F8;padding:12px 14px;border-radius:12px;font-weight:700;letter-spacing:0.04em;">${input.licenseKey}</p>
      <p>Open the FinTrack app → Profile → Cloud and paste this key.</p>
      <p style="margin-top:20px;"><a href="${url}/app" style="display:inline-block;background:#7C6CF0;color:#fff;text-decoration:none;padding:12px 18px;border-radius:12px;font-weight:700;">Open dashboard</a></p>
    `,
    text: `Welcome to FinTrack. License: ${input.licenseKey}. Trial ends ${input.trialEndsAt.toISOString()}. Dashboard: ${url}/app`,
    idempotencyKey: `trial-welcome/${input.to}/${input.licenseKey}`,
  });
}

export async function sendPaymentSuccessEmail(input: {
  organizationId: string;
  to?: string;
  name?: string;
  planName?: string;
  billingCycle: string;
  endsAt: Date;
  amountLabel?: string;
  paymentId?: string;
}) {
  const cycleLabel =
    input.billingCycle === "yearly"
      ? "yearly"
      : input.billingCycle === "two_year"
        ? "2-year"
        : "monthly";
  return notifyOrganization({
    organizationId: input.organizationId,
    alsoTo: input.to ? [input.to] : undefined,
    subject: "FinTrack payment confirmed",
    title: "Payment successful",
    htmlBody: `
      <p>Hi${input.name ? ` ${input.name.split(" ")[0]}` : ""},</p>
      <p>Your FinTrack subscription is active${input.planName ? ` on the <strong>${input.planName}</strong> plan` : ""} (${cycleLabel}).</p>
      ${input.amountLabel ? `<p><strong>Paid:</strong> ${input.amountLabel}</p>` : ""}
      <p><strong>Valid until:</strong> ${input.endsAt.toUTCString()}</p>
      <p>Keep using the dashboard and mobile app with your license key.</p>
      <p style="margin-top:20px;"><a href="${appUrl()}/app/billing" style="display:inline-block;background:#7C6CF0;color:#fff;text-decoration:none;padding:12px 18px;border-radius:12px;font-weight:700;">View billing</a></p>
    `,
    text: `FinTrack payment confirmed. Valid until ${input.endsAt.toISOString()}.`,
    idempotencyKey: `payment-ok/${input.paymentId || input.organizationId}/${input.endsAt.toISOString().slice(0, 10)}`,
  });
}

export async function sendLicenseIssuedEmail(input: {
  organizationId: string;
  licenseKey: string;
  expiresAt?: Date | null;
  deviceLabel?: string | null;
}) {
  return notifyOrganization({
    organizationId: input.organizationId,
    subject: "Your FinTrack mobile license key",
    title: "New license key",
    htmlBody: `
      <p>A mobile license was issued for your FinTrack account.</p>
      <p style="font-family:ui-monospace,monospace;background:#F3F0F8;padding:12px 14px;border-radius:12px;font-weight:700;letter-spacing:0.04em;">${input.licenseKey}</p>
      ${input.expiresAt ? `<p><strong>Expires:</strong> ${input.expiresAt.toUTCString()}</p>` : ""}
      ${input.deviceLabel ? `<p><strong>Device:</strong> ${input.deviceLabel}</p>` : ""}
      <p>In the app: Profile → Cloud → paste the key.</p>
    `,
    text: `FinTrack license: ${input.licenseKey}`,
    idempotencyKey: `license/${input.licenseKey}`,
  });
}

export async function sendAccountCreatedCheckoutEmail(input: {
  to: string;
  name: string;
  organizationName: string;
  licenseKey: string;
}) {
  return sendEmail({
    to: input.to,
    subject: "FinTrack account created — complete payment",
    title: "Account ready",
    htmlBody: `
      <p>Hi ${input.name.split(" ")[0] || "there"},</p>
      <p>We created <strong>${input.organizationName}</strong> on FinTrack. Finish Razorpay checkout to activate your plan.</p>
      <p style="margin:18px 0 8px;"><strong>Mobile license key</strong> (works after payment)</p>
      <p style="font-family:ui-monospace,monospace;background:#F3F0F8;padding:12px 14px;border-radius:12px;font-weight:700;">${input.licenseKey}</p>
      <p style="margin-top:20px;"><a href="${appUrl()}/app" style="display:inline-block;background:#7C6CF0;color:#fff;text-decoration:none;padding:12px 18px;border-radius:12px;font-weight:700;">Open FinTrack</a></p>
    `,
    text: `FinTrack account created. License: ${input.licenseKey}`,
    idempotencyKey: `checkout-account/${input.to}/${input.licenseKey}`,
  });
}

/** Generic client notification (bills, reminders, etc.). */
export async function sendClientNotificationEmail(input: {
  organizationId: string;
  subject: string;
  title: string;
  message: string;
  alsoTo?: string[];
}) {
  return notifyOrganization({
    organizationId: input.organizationId,
    alsoTo: input.alsoTo,
    subject: input.subject,
    title: input.title,
    htmlBody: `<p>${input.message.replace(/\n/g, "<br/>")}</p>`,
    text: input.message,
  });
}

export async function sendUserInviteEmail(input: {
  to: string;
  name: string;
  organizationName: string;
  tempPassword: string;
  role: string;
  licenseKey?: string | null;
}) {
  const login = `${appUrl()}/app/login`;
  return sendEmail({
    to: input.to,
    subject: `You're invited to FinTrack — ${input.organizationName}`,
    title: `Welcome, ${input.name.split(" ")[0] || "there"}`,
    htmlBody: `
      <p>You were added to <strong>${input.organizationName}</strong> on FinTrack (${input.role}).</p>
      <p><strong>Login email:</strong> ${input.to}</p>
      <p><strong>Temporary password:</strong></p>
      <p style="font-family:ui-monospace,monospace;background:#F3F0F8;padding:12px 14px;border-radius:12px;font-weight:700;">${input.tempPassword}</p>
      ${
        input.licenseKey
          ? `<p style="margin:18px 0 8px;"><strong>Mobile license key</strong></p>
      <p style="font-family:ui-monospace,monospace;background:#F3F0F8;padding:12px 14px;border-radius:12px;font-weight:700;">${input.licenseKey}</p>`
          : ""
      }
      <p>Sign in, then set a new password under <strong>Account</strong>. You can also use Forgot password on the login page.</p>
      <p style="margin-top:20px;"><a href="${login}" style="display:inline-block;background:#7C6CF0;color:#fff;text-decoration:none;padding:12px 18px;border-radius:12px;font-weight:700;">Sign in</a></p>
    `,
    text: `FinTrack invite for ${input.organizationName}. Login: ${login} Email: ${input.to} Password: ${input.tempPassword}${input.licenseKey ? ` License: ${input.licenseKey}` : ""}`,
    idempotencyKey: `invite/${input.to}/${input.organizationName}/${Date.now()}`,
  });
}

export async function sendPasswordResetEmail(input: {
  to: string;
  name?: string;
  resetUrl: string;
}) {
  return sendEmail({
    to: input.to,
    subject: "Reset your FinTrack password",
    title: "Password reset",
    htmlBody: `
      <p>Hi${input.name ? ` ${input.name.split(" ")[0]}` : ""},</p>
      <p>We received a request to reset your FinTrack password. This link expires in 1 hour.</p>
      <p style="margin-top:20px;"><a href="${input.resetUrl}" style="display:inline-block;background:#7C6CF0;color:#fff;text-decoration:none;padding:12px 18px;border-radius:12px;font-weight:700;">Choose a new password</a></p>
      <p style="margin-top:16px;font-size:13px;color:#8B8499;">If you didn’t ask for this, you can ignore this email.</p>
    `,
    text: `Reset your FinTrack password: ${input.resetUrl}`,
  });
}

export async function sendSplitInviteEmail(input: {
  to: string;
  memberName: string;
  hostName: string;
  title: string;
  shareLabel: string;
  inviteUrl: string;
  downloadUrl?: string;
}) {
  const download =
    input.downloadUrl || `${appUrl()}/downloads/fintrack.apk`;
  return sendEmail({
    to: input.to,
    subject: `${input.hostName} split “${input.title}” with you on FinTrack`,
    title: "You’re on a split bill",
    htmlBody: `
      <p>Hi ${input.memberName},</p>
      <p><strong>${input.hostName}</strong> added you to <strong>${input.title}</strong>.</p>
      <p>Your share: <strong>${input.shareLabel}</strong></p>
      <p style="margin-top:20px;"><a href="${input.inviteUrl}" style="display:inline-block;background:#7C6CF0;color:#fff;text-decoration:none;padding:12px 18px;border-radius:12px;font-weight:700;">View split &amp; settle</a></p>
      <p style="margin-top:14px;font-size:13px;">New to FinTrack? <a href="${download}">Download the Android app</a> to track money with friends.</p>
    `,
    text: `${input.hostName} split "${input.title}" with you. Your share: ${input.shareLabel}. Open: ${input.inviteUrl}`,
  });
}
