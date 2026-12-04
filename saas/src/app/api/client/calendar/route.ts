import { requireClient } from "@/lib/auth";
import { jsonOk } from "@/lib/api";
import { clientCatch } from "@/lib/client-api";
import { prisma } from "@/lib/prisma";
import { endOfDay, startOfDay } from "date-fns";

export async function GET(req: Request) {
  try {
    const session = await requireClient(req);
    const url = new URL(req.url);
    const dateParam = url.searchParams.get("date");
    const day = dateParam ? new Date(dateParam) : new Date();
    const from = startOfDay(day);
    const to = endOfDay(day);
    const orgId = session.organizationId;

    const [bills, installments, income] = await Promise.all([
      prisma.recurringPaymentOccurrence.findMany({
        where: {
          dueDate: { gte: from, lte: to },
          rule: { organizationId: orgId },
        },
        include: { rule: true },
      }),
      prisma.loanInstallment.findMany({
        where: {
          dueDate: { gte: from, lte: to },
          loan: { organizationId: orgId },
        },
        include: { loan: true },
      }),
      prisma.incomeRecord.findMany({
        where: {
          organizationId: orgId,
          expectedAt: { gte: from, lte: to },
        },
        include: { salarySchedule: true },
      }),
    ]);

    return jsonOk({
      date: from.toISOString(),
      bills,
      loanInstallments: installments,
      income,
    });
  } catch (e) {
    return clientCatch(e, "Failed to load calendar");
  }
}
