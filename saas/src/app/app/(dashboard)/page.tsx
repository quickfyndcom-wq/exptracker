import { redirect } from "next/navigation";
import { prisma } from "@/lib/prisma";
import { readClientSession } from "@/lib/auth";
import { ClientDashboard } from "@/components/client/ClientDashboard";
import { subDays } from "date-fns";

export default async function ClientOverviewPage() {
  const session = await readClientSession();
  if (!session) redirect("/app/login");

  const orgId = session.organizationId;
  const from = subDays(new Date(), 370);

  const [wallets, transactions, budgets, savingsGoals] = await Promise.all([
    prisma.wallet.findMany({
      where: { organizationId: orgId, isActive: true },
      orderBy: { name: "asc" },
    }),
    prisma.transaction.findMany({
      where: {
        organizationId: orgId,
        occurredAt: { gte: from },
      },
      orderBy: { occurredAt: "desc" },
      include: { category: true, wallet: true },
    }),
    prisma.budget.findMany({
      where: { organizationId: orgId, isActive: true },
      include: { category: true },
      take: 4,
    }),
    prisma.savingsGoal.findMany({
      where: { organizationId: orgId, isActive: true },
      take: 4,
    }),
  ]);

  const startOfMonth = new Date();
  startOfMonth.setDate(1);
  startOfMonth.setHours(0, 0, 0, 0);
  const monthExpenses = transactions.filter(
    (t) => t.type === "expense" && new Date(t.occurredAt) >= startOfMonth,
  );

  const budgetCards = budgets.map((b) => {
    const spentMinor = b.categoryId
      ? monthExpenses
          .filter((t) => t.categoryId === b.categoryId)
          .reduce((s, t) => s + t.amountMinor, 0)
      : monthExpenses.reduce((s, t) => s + t.amountMinor, 0);
    return {
      id: b.id,
      name: b.name,
      limitMinor: b.limitMinor,
      spentMinor,
      currency: b.currency,
    };
  });

  return (
    <ClientDashboard
      userName={session.name}
      orgName={session.organizationName}
      wallets={wallets}
      transactions={transactions}
      budgets={budgetCards}
      savingsGoals={savingsGoals.map((g) => ({
        id: g.id,
        name: g.name,
        targetMinor: g.targetMinor,
        savedMinor: g.savedMinor,
        currency: g.currency,
      }))}
    />
  );
}
