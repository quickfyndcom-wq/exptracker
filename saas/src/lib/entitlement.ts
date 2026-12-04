import { differenceInCalendarDays, differenceInHours, differenceInMinutes } from "date-fns";
import { prisma } from "@/lib/prisma";

export type EntitlementStatus =
  | "active"
  | "trialing"
  | "expired"
  | "suspended";

export type OrgEntitlement = {
  status: EntitlementStatus;
  accessAllowed: boolean;
  mustPay: boolean;
  organizationStatus: string;
  subscriptionStatus: string | null;
  planName: string | null;
  planCode: string | null;
  trialEndsAt: string | null;
  endsAt: string | null;
  /** Whole days left (0 on last day). Null when not trialing. */
  daysLeft: number | null;
  hoursLeft: number | null;
  minutesLeft: number | null;
  label: string;
};

function countdown(until: Date, now: Date) {
  const ms = until.getTime() - now.getTime();
  if (ms <= 0) {
    return { daysLeft: 0, hoursLeft: 0, minutesLeft: 0, remaining: false };
  }
  return {
    daysLeft: Math.max(0, differenceInCalendarDays(until, now)),
    hoursLeft: Math.max(0, differenceInHours(until, now)),
    minutesLeft: Math.max(0, differenceInMinutes(until, now)),
    remaining: true,
  };
}

/**
 * Resolve whether an org still has product access (paid or in-trial).
 * Trial = full access until trialEndsAt; after that must pay to continue.
 */
export async function getOrgEntitlement(
  organizationId: string,
): Promise<OrgEntitlement> {
  const now = new Date();
  const org = await prisma.organization.findUnique({
    where: { id: organizationId },
    select: { status: true },
  });

  if (!org) {
    return {
      status: "suspended",
      accessAllowed: false,
      mustPay: false,
      organizationStatus: "MISSING",
      subscriptionStatus: null,
      planName: null,
      planCode: null,
      trialEndsAt: null,
      endsAt: null,
      daysLeft: null,
      hoursLeft: null,
      minutesLeft: null,
      label: "Organization not found",
    };
  }

  if (org.status === "SUSPENDED" || org.status === "CANCELLED") {
    return {
      status: "suspended",
      accessAllowed: false,
      mustPay: false,
      organizationStatus: org.status,
      subscriptionStatus: null,
      planName: null,
      planCode: null,
      trialEndsAt: null,
      endsAt: null,
      daysLeft: null,
      hoursLeft: null,
      minutesLeft: null,
      label:
        org.status === "SUSPENDED"
          ? "Account suspended"
          : "Account cancelled",
    };
  }

  const subscription = await prisma.subscription.findFirst({
    where: { organizationId },
    include: { plan: true },
    orderBy: { createdAt: "desc" },
  });

  const trialEndsAt = subscription?.trialEndsAt ?? null;
  const endsAt = subscription?.endsAt ?? null;
  const subStatus = subscription?.status ?? null;

  // Paid and still valid
  if (subStatus === "ACTIVE") {
    if (endsAt && endsAt.getTime() <= now.getTime()) {
      return {
        status: "expired",
        accessAllowed: false,
        mustPay: true,
        organizationStatus: org.status,
        subscriptionStatus: subStatus,
        planName: subscription?.plan.name ?? null,
        planCode: subscription?.plan.code ?? null,
        trialEndsAt: trialEndsAt?.toISOString() ?? null,
        endsAt: endsAt.toISOString(),
        daysLeft: 0,
        hoursLeft: 0,
        minutesLeft: 0,
        label: "Subscription ended — pay to continue",
      };
    }
    return {
      status: "active",
      accessAllowed: true,
      mustPay: false,
      organizationStatus: org.status,
      subscriptionStatus: subStatus,
      planName: subscription?.plan.name ?? null,
      planCode: subscription?.plan.code ?? null,
      trialEndsAt: trialEndsAt?.toISOString() ?? null,
      endsAt: endsAt?.toISOString() ?? null,
      daysLeft: null,
      hoursLeft: null,
      minutesLeft: null,
      label: "Active subscription",
    };
  }

  // Trialing
  if (subStatus === "TRIALING") {
    const end = trialEndsAt ?? endsAt;
    if (end && end.getTime() > now.getTime()) {
      const c = countdown(end, now);
      const dayLabel =
        c.daysLeft <= 0
          ? c.hoursLeft <= 1
            ? "less than 1 hour left"
            : `${c.hoursLeft} hours left`
          : c.daysLeft === 1
            ? "1 day left"
            : `${c.daysLeft} days left`;
      return {
        status: "trialing",
        accessAllowed: true,
        mustPay: false,
        organizationStatus: org.status,
        subscriptionStatus: subStatus,
        planName: subscription?.plan.name ?? null,
        planCode: subscription?.plan.code ?? null,
        trialEndsAt: end.toISOString(),
        endsAt: endsAt?.toISOString() ?? null,
        daysLeft: c.daysLeft,
        hoursLeft: c.hoursLeft,
        minutesLeft: c.minutesLeft,
        label: `Free trial · ${dayLabel}`,
      };
    }

    // Trial ended — full lock until payment
    return {
      status: "expired",
      accessAllowed: false,
      mustPay: true,
      organizationStatus: org.status,
      subscriptionStatus: subStatus,
      planName: subscription?.plan.name ?? null,
      planCode: subscription?.plan.code ?? null,
      trialEndsAt: end?.toISOString() ?? null,
      endsAt: endsAt?.toISOString() ?? null,
      daysLeft: 0,
      hoursLeft: 0,
      minutesLeft: 0,
      label: "Trial ended — pay to continue",
    };
  }

  // No subscription / unknown — treat as must pay
  return {
    status: "expired",
    accessAllowed: false,
    mustPay: true,
    organizationStatus: org.status,
    subscriptionStatus: subStatus,
    planName: subscription?.plan.name ?? null,
    planCode: subscription?.plan.code ?? null,
    trialEndsAt: trialEndsAt?.toISOString() ?? null,
    endsAt: endsAt?.toISOString() ?? null,
    daysLeft: 0,
    hoursLeft: 0,
    minutesLeft: 0,
    label: "No active plan — pay to continue",
  };
}
