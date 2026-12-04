import { requireClient } from "@/lib/auth";
import { jsonError, jsonOk } from "@/lib/api";
import { prisma } from "@/lib/prisma";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const orgId = session.organizationId;
    const startOfMonth = new Date();
    startOfMonth.setDate(1);
    startOfMonth.setHours(0, 0, 0, 0);

    const [wallets, monthTx, recent] = await Promise.all([
      prisma.wallet.findMany({
        where: { organizationId: orgId, isActive: true },
        orderBy: { name: "asc" },
      }),
      prisma.transaction.findMany({
        where: {
          organizationId: orgId,
          occurredAt: { gte: startOfMonth },
        },
      }),
      prisma.transaction.findMany({
        where: { organizationId: orgId },
        orderBy: { occurredAt: "desc" },
        take: 8,
        include: { category: true, wallet: true },
      }),
    ]);

    const netWorth = wallets
      .filter((w) => w.includeInTotal)
      .reduce((sum, w) => sum + w.balanceMinor, 0);

    let incomeMinor = 0;
    let expenseMinor = 0;
    for (const tx of monthTx) {
      if (tx.type === "income") incomeMinor += tx.amountMinor;
      if (tx.type === "expense") expenseMinor += tx.amountMinor;
    }

    return jsonOk({
      organizationName: session.organizationName,
      netWorthMinor: netWorth,
      incomeMinor,
      expenseMinor,
      balanceMinor: incomeMinor - expenseMinor,
      walletCount: wallets.length,
      wallets,
      recent,
    });
  } catch (e) {
    if (e instanceof Error && e.message === "UNAUTHORIZED") {
      return jsonError("Unauthorized", 401);
    }
    if (e instanceof Error && e.message === "ORG_SUSPENDED") {
      return jsonError("Organization access is suspended", 403);
    }
    return jsonError("Failed to load summary", 500);
  }
}
