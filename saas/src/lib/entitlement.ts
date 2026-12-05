import { differenceInCalendarDays, differenceInHours, differenceInMinutes } from "date-fns";
import { prisma } from "@/lib/prisma";

export type EntitlementStatus =
  | "active"
  | "trialing"
  | "free"
  | "expired"
  | "suspended";

export type OrgEntitlement = {
  status: EntitlementStatus;
  accessAllowed: boolean;
  /** True when on Free (limited) or trial ended — show upgrade CTAs. */
  mustPay: boolean;
  limited: boolean;
  organizationStatus: string;
  subscriptionStatus: string | null;
  planName: string | null;
  planCode: string | null;
  features: string[];
  trialEndsAt: string | null;
  endsAt: string | null;
  /** Whole days left (0 on last day). Null when not trialing. */
  daysLeft: number | null;
  hoursLeft: number | null;
  minutesLeft: number | null;
  label: string;
};

function parseFeatures(featuresJson: string | null | undefined): string[] {
  if (!featuresJson) return [];
  try {
    const v = JSON.parse(featuresJson);
    return Array.isArray(v) ? v.map(String) : [];
  } catch {
    return [];
  }
}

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
      limited: true,
      organizationStatus: "MISSING",
      subscriptionStatus: null,
      planName: null,
      planCode: null,
      features: [],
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
      limited: true,
      organizationStatus: org.status,
      subscriptionStatus: null,
      planName: null,
      planCode: null,
      features: [],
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

  const planFeatures = parseFeatures(subscription?.plan.featuresJson);
  const planCode = subscription?.plan.code ?? null;

  // Free forever (limited)
  if (subStatus === "ACTIVE" && planCode === "free") {
    return {
      status: "free",
      accessAllowed: true,
      mustPay: true,
      limited: true,
      organizationStatus: org.status,
      subscriptionStatus: subStatus,
      planName: subscription?.plan.name ?? "Free",
      planCode: "free",
      features: planFeatures,
      trialEndsAt: trialEndsAt?.toISOString() ?? null,
      endsAt: endsAt?.toISOString() ?? null,
      daysLeft: null,
      hoursLeft: null,
      minutesLeft: null,
      label: "Free plan · limited features — upgrade for full access",
    };
  }

  // Paid and still valid
  if (subStatus === "ACTIVE") {
    if (endsAt && endsAt.getTime() <= now.getTime()) {
      return {
        status: "free",
        accessAllowed: true,
        mustPay: true,
        limited: true,
        organizationStatus: org.status,
        subscriptionStatus: subStatus,
        planName: "Free",
        planCode: "free",
        features: parseFeatures(
          (
            await prisma.plan.findFirst({ where: { code: "free" } })
          )?.featuresJson,
        ),
        trialEndsAt: trialEndsAt?.toISOString() ?? null,
        endsAt: endsAt.toISOString(),
        daysLeft: 0,
        hoursLeft: 0,
        minutesLeft: 0,
        label: "Subscription ended — you're on Free (limited). Upgrade anytime.",
      };
    }
    return {
      status: "active",
      accessAllowed: true,
      mustPay: false,
      limited: false,
      organizationStatus: org.status,
      subscriptionStatus: subStatus,
      planName: subscription?.plan.name ?? null,
      planCode,
      features: planFeatures,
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
        limited: false,
        organizationStatus: org.status,
        subscriptionStatus: subStatus,
        planName: subscription?.plan.name ?? null,
        planCode,
        features: planFeatures.length
          ? planFeatures
          : parseFeatures(
              (
                await prisma.plan.findFirst({ where: { code: "trial" } })
              )?.featuresJson,
            ),
        trialEndsAt: end.toISOString(),
        endsAt: endsAt?.toISOString() ?? null,
        daysLeft: c.daysLeft,
        hoursLeft: c.hoursLeft,
        minutesLeft: c.minutesLeft,
        label: `Full-access trial · ${dayLabel}`,
      };
    }

    // Trial ended — drop to Free (limited), not a hard lock
    const freePlan = await prisma.plan.findFirst({ where: { code: "free" } });
    return {
      status: "free",
      accessAllowed: true,
      mustPay: true,
      limited: true,
      organizationStatus: org.status,
      subscriptionStatus: subStatus,
      planName: freePlan?.name ?? "Free",
      planCode: "free",
      features: parseFeatures(freePlan?.featuresJson),
      trialEndsAt: end?.toISOString() ?? null,
      endsAt: endsAt?.toISOString() ?? null,
      daysLeft: 0,
      hoursLeft: 0,
      minutesLeft: 0,
      label:
        "Trial ended — Free (limited) is still available. Subscribe for full features.",
    };
  }

  // No subscription — Free limited
  const freePlan = await prisma.plan.findFirst({ where: { code: "free" } });
  return {
    status: "free",
    accessAllowed: true,
    mustPay: true,
    limited: true,
    organizationStatus: org.status,
    subscriptionStatus: subStatus,
    planName: freePlan?.name ?? "Free",
    planCode: "free",
    features: parseFeatures(freePlan?.featuresJson),
    trialEndsAt: trialEndsAt?.toISOString() ?? null,
    endsAt: endsAt?.toISOString() ?? null,
    daysLeft: null,
    hoursLeft: null,
    minutesLeft: null,
    label: "Free plan · limited features — upgrade anytime",
  };
}
