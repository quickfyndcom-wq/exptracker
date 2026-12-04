import { prisma } from "@/lib/prisma";
import Link from "next/link";

function statusBadge(status: string) {
  if (status === "ACTIVE") return "badge badge-active";
  if (status === "TRIAL" || status === "TRIALING") return "badge badge-trial";
  return "badge badge-suspended";
}

export default async function AdminOverviewPage() {
  const [
    orgs,
    activeOrgs,
    plans,
    licenses,
    activeLicenses,
    revenueOrgs,
    recentOrgs,
  ] = await Promise.all([
    prisma.organization.count(),
    prisma.organization.count({ where: { status: "ACTIVE" } }),
    prisma.plan.count({ where: { isActive: true } }),
    prisma.license.count(),
    prisma.license.count({ where: { status: "ACTIVE" } }),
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
    prisma.organization.findMany({
      orderBy: { createdAt: "desc" },
      take: 6,
      include: {
        subscriptions: {
          include: { plan: true },
          orderBy: { createdAt: "desc" },
          take: 1,
        },
        _count: { select: { licenses: true, users: true } },
      },
    }),
  ]);

  const mrr = revenueOrgs.reduce((sum, org) => {
    const sub = org.subscriptions[0];
    if (!sub) return sum;
    return (
      sum +
      (sub.billingCycle === "yearly"
        ? sub.plan.priceYearly / 12
        : sub.plan.priceMonthly)
    );
  }, 0);

  const cards = [
    {
      label: "Clients",
      value: String(orgs),
      hint: `${activeOrgs} active`,
      tone: "teal",
    },
    {
      label: "MRR",
      value: `AED ${mrr.toFixed(0)}`,
      hint: "Recurring this month",
      tone: "gold",
    },
    {
      label: "Plans",
      value: String(plans),
      hint: "Live packages",
      tone: "teal",
    },
    {
      label: "Licenses",
      value: String(activeLicenses),
      hint: `${licenses} issued total`,
      tone: "gold",
    },
  ];

  return (
    <div className="space-y-7">
      <section className="hero-band fade-up p-7 md:p-9">
        <div className="relative flex flex-col md:flex-row md:items-end md:justify-between gap-6">
          <div className="max-w-xl">
            <p className="text-xs font-extrabold uppercase tracking-[0.2em] text-[rgba(215,235,230,0.55)] mb-3">
              Today&apos;s pulse
            </p>
            <h1 className="display text-4xl md:text-5xl leading-[1.05]">
              Keep every client
              <br />
              subscription in view.
            </h1>
            <p className="mt-4 text-[rgba(215,235,230,0.72)] max-w-md">
              Onboard firms, attach plans, and issue device keys without leaving
              this console.
            </p>
          </div>
          <div className="flex gap-3">
            <Link href="/admin/clients" className="btn btn-primary">
              Add client
            </Link>
            <Link
              href="/admin/licenses"
              className="btn btn-ghost"
              style={{
                background: "rgba(255,255,255,0.08)",
                borderColor: "rgba(255,255,255,0.14)",
                color: "white",
              }}
            >
              Issue key
            </Link>
          </div>
        </div>
      </section>

      <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {cards.map((c, i) => (
          <div
            key={c.label}
            className={`card stat-card p-5 fade-up fade-up-delay-${i + 1}`}
          >
            <div className="flex items-center justify-between">
              <p className="text-xs font-extrabold uppercase tracking-[0.14em] text-[var(--muted)]">
                {c.label}
              </p>
              <span
                className="h-2.5 w-2.5 rounded-full"
                style={{
                  background:
                    c.tone === "gold" ? "var(--accent)" : "var(--brand)",
                  boxShadow:
                    c.tone === "gold"
                      ? "0 0 0 4px rgba(244,184,96,0.2)"
                      : "0 0 0 4px rgba(15,159,134,0.18)",
                }}
              />
            </div>
            <p className="display text-4xl mt-4 tracking-tight">{c.value}</p>
            <p className="text-sm text-[var(--muted)] mt-2">{c.hint}</p>
          </div>
        ))}
      </section>

      <section className="panel overflow-hidden fade-up fade-up-delay-2">
        <div className="px-5 py-4 border-b border-[var(--line)] flex items-center justify-between">
          <div>
            <h2 className="display text-2xl">Recent clients</h2>
            <p className="text-sm text-[var(--muted)] mt-0.5">
              Latest organizations with plan access
            </p>
          </div>
          <Link
            href="/admin/clients"
            className="text-sm font-bold text-[var(--brand-deep)]"
          >
            View all →
          </Link>
        </div>
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>Client</th>
                <th>Status</th>
                <th>Plan</th>
                <th>Users</th>
                <th>Licenses</th>
              </tr>
            </thead>
            <tbody>
              {recentOrgs.map((org) => (
                <tr key={org.id}>
                  <td>
                    <div className="font-bold">{org.name}</div>
                    <div className="text-sm text-[var(--muted)]">
                      {org.contactEmail}
                    </div>
                  </td>
                  <td>
                    <span className={statusBadge(org.status)}>{org.status}</span>
                  </td>
                  <td className="font-semibold">
                    {org.subscriptions[0]?.plan.name ?? "—"}
                  </td>
                  <td>{org._count.users}</td>
                  <td>{org._count.licenses}</td>
                </tr>
              ))}
              {recentOrgs.length === 0 && (
                <tr>
                  <td className="text-[var(--muted)]" colSpan={5}>
                    No clients yet. Create your first subscribed organization.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
