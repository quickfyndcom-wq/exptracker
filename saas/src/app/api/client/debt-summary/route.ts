import { requireClient } from "@/lib/auth";
import { jsonOk } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const orgId = session.organizationId;
    const [loans, cards, debts] = await Promise.all([
      prisma.loan.findMany({
        where: { organizationId: orgId, status: "active" },
      }),
      prisma.creditCard.findMany({
        where: { organizationId: orgId, isActive: true },
      }),
      prisma.personalDebt.findMany({
        where: { organizationId: orgId, status: "open" },
      }),
    ]);

    const loanOutstanding = loans.reduce((s, l) => s + l.outstandingMinor, 0);
    const cardOutstanding = cards.reduce((s, c) => s + c.outstandingMinor, 0);
    const borrowed = debts
      .filter((d) => d.direction === "borrowed")
      .reduce((s, d) => s + d.outstandingMinor, 0);
    const lent = debts
      .filter((d) => d.direction === "lent")
      .reduce((s, d) => s + d.outstandingMinor, 0);

    return jsonOk({
      loanOutstandingMinor: loanOutstanding,
      cardOutstandingMinor: cardOutstanding,
      borrowedMinor: borrowed,
      lentMinor: lent,
      totalLiabilityMinor: loanOutstanding + cardOutstanding + borrowed,
      loans,
      cards,
      debts,
    });
  } catch (e) {
    return clientCatch(e, "Failed to load debt summary");
  }
}
