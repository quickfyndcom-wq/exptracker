import { requireAdmin } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";
import { prisma } from "@/lib/prisma";

export async function GET() {
  try {
    await requireAdmin();
    const [orgs, activeOrgs, plans, licenses, activeLicenses, subs, revenueOrgs] =
      await Promise.all([
        prisma.organization.count(),
        prisma.organization.count({ where: { status: "ACTIVE" } }),
        prisma.plan.count({ where: { isActive: true } }),
        prisma.license.count(),
        prisma.license.count({ where: { status: "ACTIVE" } }),
        prisma.subscription.findMany({
          where: { status: { in: ["ACTIVE", "TRIALING"] } },
          include: { plan: true },
        }),
        prisma.organization.findMany({
          where: { status: "ACTIVE" },
          include: {
            subscriptions: {
              where: { status: "ACTIVE" },
              include: { plan: true },
              take: 1,
              orderBy: { createdAt: "desc" },
            },
          },
        }),
      ]);

    const mrr = revenueOrgs.reduce((sum, org) => {
      const sub = org.subscriptions[0];
      if (!sub) return sum;
      return sum + (sub.billingCycle === "yearly"
        ? sub.plan.priceYearly / 12
        : sub.plan.priceMonthly);
    }, 0);

    const recentOrgs = await prisma.organization.findMany({
      orderBy: { createdAt: "desc" },
      take: 5,
      include: {
        subscriptions: {
          include: { plan: true },
          orderBy: { createdAt: "desc" },
          take: 1,
        },
        _count: { select: { licenses: true, users: true } },
      },
    });

    return jsonOk({
      orgs,
      activeOrgs,
      plans,
      licenses,
      activeLicenses,
      activeSubscriptions: subs.length,
      mrr: Math.round(mrr * 100) / 100,
      recentOrgs,
    });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    return jsonError("Failed to load stats", 500);
  }
}
