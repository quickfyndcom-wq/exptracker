import { startOfDay, differenceInCalendarDays, format } from "date-fns";
import { prisma } from "@/lib/prisma";
import { formatMoney } from "@/lib/money";
import { sendClientNotificationEmail } from "@/lib/email";

type AlertKind = "upcoming" | "overdue";
type SourceType = "bill_occurrence" | "loan_installment";

function dayKey(d: Date) {
  return format(d, "yyyy-MM-dd");
}

async function claimAlert(input: {
  organizationId: string;
  channel: "email" | "app";
  kind: AlertKind;
  sourceType: SourceType;
  sourceId: string;
  alertKey: string;
}) {
  try {
    await prisma.dueAlertLog.create({
      data: {
        organizationId: input.organizationId,
        channel: input.channel,
        kind: input.kind,
        sourceType: input.sourceType,
        sourceId: input.sourceId,
        alertKey: input.alertKey,
      },
    });
    return true;
  } catch {
    // Unique alertKey → already sent
    return false;
  }
}

async function pushAppNotification(input: {
  organizationId: string;
  kind: AlertKind;
  title: string;
  body: string;
  href: string;
  sourceType: SourceType;
  sourceId: string;
  alertKey: string;
}) {
  const claimed = await claimAlert({
    organizationId: input.organizationId,
    channel: "app",
    kind: input.kind,
    sourceType: input.sourceType,
    sourceId: input.sourceId,
    alertKey: input.alertKey,
  });
  if (!claimed) return false;

  await prisma.appNotification.create({
    data: {
      organizationId: input.organizationId,
      kind: input.kind === "upcoming" ? "upcoming_due" : "overdue",
      title: input.title,
      body: input.body,
      href: input.href,
      sourceType: input.sourceType,
      sourceId: input.sourceId,
    },
  });
  return true;
}

async function pushEmail(input: {
  organizationId: string;
  kind: AlertKind;
  title: string;
  subject: string;
  message: string;
  sourceType: SourceType;
  sourceId: string;
  alertKey: string;
}) {
  const claimed = await claimAlert({
    organizationId: input.organizationId,
    channel: "email",
    kind: input.kind,
    sourceType: input.sourceType,
    sourceId: input.sourceId,
    alertKey: input.alertKey,
  });
  if (!claimed) return false;

  await sendClientNotificationEmail({
    organizationId: input.organizationId,
    subject: input.subject,
    title: input.title,
    message: input.message,
  });
  return true;
}

/** Mark past unpaid bill occurrences as overdue. */
export async function refreshOverdueStatuses(organizationId?: string) {
  const today = startOfDay(new Date());
  const where = {
    status: "due" as const,
    dueDate: { lt: today },
    ...(organizationId
      ? { rule: { organizationId, isActive: true } }
      : { rule: { isActive: true } }),
  };
  const result = await prisma.recurringPaymentOccurrence.updateMany({
    where,
    data: { status: "overdue" },
  });
  return result.count;
}

/**
 * Process upcoming + overdue alerts for bills and loan EMIs.
 * Safe to run daily (or on demand) — uses DueAlertLog for idempotency.
 */
export async function processDueAlerts(options?: {
  organizationId?: string;
}) {
  const today = startOfDay(new Date());
  const orgFilter = options?.organizationId
    ? { organizationId: options.organizationId }
    : {};

  const overdueFlipped = await refreshOverdueStatuses(options?.organizationId);

  let emailed = 0;
  let apped = 0;

  const billOccs = await prisma.recurringPaymentOccurrence.findMany({
    where: {
      status: { in: ["due", "overdue"] },
      rule: { isActive: true, ...orgFilter },
    },
    include: {
      rule: true,
    },
    take: 500,
  });

  for (const occ of billOccs) {
    const rule = occ.rule;
    const due = startOfDay(occ.dueDate);
    const daysUntil = differenceInCalendarDays(due, today);
    const amount = formatMoney(occ.amountMinor, occ.currency);
    const dueLabel = format(due, "MMM d, yyyy");

    const isOverdue = daysUntil < 0 || occ.status === "overdue";
    const isUpcoming =
      !isOverdue &&
      daysUntil >= 0 &&
      daysUntil <= Math.max(0, rule.alertDaysBefore);

    if (isOverdue && rule.alertOverdue) {
      const title = `Overdue: ${rule.name}`;
      const body = `${rule.name} of ${amount} was due on ${dueLabel}. Please pay it to avoid late fees.`;
      const day = dayKey(today);

      if (rule.alertApp) {
        if (
          await pushAppNotification({
            organizationId: rule.organizationId,
            kind: "overdue",
            title,
            body,
            href: "/app/bills",
            sourceType: "bill_occurrence",
            sourceId: occ.id,
            alertKey: `app:overdue:bill:${occ.id}:${day}`,
          })
        ) {
          apped += 1;
        }
      }
      if (rule.alertEmail) {
        if (
          await pushEmail({
            organizationId: rule.organizationId,
            kind: "overdue",
            title,
            subject: `FinTrack — overdue bill: ${rule.name}`,
            message: body,
            sourceType: "bill_occurrence",
            sourceId: occ.id,
            alertKey: `email:overdue:bill:${occ.id}:${day}`,
          })
        ) {
          emailed += 1;
        }
      }
    } else if (isUpcoming && rule.alertUpcoming) {
      const title =
        daysUntil === 0
          ? `Due today: ${rule.name}`
          : `Upcoming due: ${rule.name}`;
      const body =
        daysUntil === 0
          ? `${rule.name} of ${amount} is due today (${dueLabel}).`
          : `${rule.name} of ${amount} is due in ${daysUntil} day${daysUntil === 1 ? "" : "s"} (${dueLabel}).`;
      const day = dayKey(today);

      if (rule.alertApp) {
        if (
          await pushAppNotification({
            organizationId: rule.organizationId,
            kind: "upcoming",
            title,
            body,
            href: "/app/bills",
            sourceType: "bill_occurrence",
            sourceId: occ.id,
            alertKey: `app:upcoming:bill:${occ.id}:${day}`,
          })
        ) {
          apped += 1;
        }
      }
      if (rule.alertEmail) {
        if (
          await pushEmail({
            organizationId: rule.organizationId,
            kind: "upcoming",
            title,
            subject: `FinTrack — ${daysUntil === 0 ? "due today" : "upcoming due"}: ${rule.name}`,
            message: body,
            sourceType: "bill_occurrence",
            sourceId: occ.id,
            alertKey: `email:upcoming:bill:${occ.id}:${day}`,
          })
        ) {
          emailed += 1;
        }
      }
    }
  }

  const loanInst = await prisma.loanInstallment.findMany({
    where: {
      status: "unpaid",
      loan: { status: "active", ...orgFilter },
    },
    include: { loan: true },
    take: 500,
  });

  for (const inst of loanInst) {
    const loan = inst.loan;
    const due = startOfDay(inst.dueDate);
    const daysUntil = differenceInCalendarDays(due, today);
    const amount = formatMoney(inst.totalMinor, loan.currency);
    const dueLabel = format(due, "MMM d, yyyy");
    const isOverdue = daysUntil < 0;
    const isUpcoming =
      !isOverdue &&
      daysUntil >= 0 &&
      daysUntil <= Math.max(0, loan.alertDaysBefore);

    if (isOverdue && loan.alertOverdue) {
      const title = `Overdue EMI: ${loan.name}`;
      const body = `EMI #${inst.sequence} for ${loan.name} (${amount}) was due on ${dueLabel}.`;
      const day = dayKey(today);

      if (loan.alertApp) {
        if (
          await pushAppNotification({
            organizationId: loan.organizationId,
            kind: "overdue",
            title,
            body,
            href: "/app/loans",
            sourceType: "loan_installment",
            sourceId: inst.id,
            alertKey: `app:overdue:loan:${inst.id}:${day}`,
          })
        ) {
          apped += 1;
        }
      }
      if (loan.alertEmail) {
        if (
          await pushEmail({
            organizationId: loan.organizationId,
            kind: "overdue",
            title,
            subject: `FinTrack — overdue EMI: ${loan.name}`,
            message: body,
            sourceType: "loan_installment",
            sourceId: inst.id,
            alertKey: `email:overdue:loan:${inst.id}:${day}`,
          })
        ) {
          emailed += 1;
        }
      }
    } else if (isUpcoming && loan.alertUpcoming) {
      const title =
        daysUntil === 0
          ? `EMI due today: ${loan.name}`
          : `Upcoming EMI: ${loan.name}`;
      const body =
        daysUntil === 0
          ? `EMI #${inst.sequence} for ${loan.name} (${amount}) is due today (${dueLabel}).`
          : `EMI #${inst.sequence} for ${loan.name} (${amount}) is due in ${daysUntil} day${daysUntil === 1 ? "" : "s"} (${dueLabel}).`;
      const day = dayKey(today);

      if (loan.alertApp) {
        if (
          await pushAppNotification({
            organizationId: loan.organizationId,
            kind: "upcoming",
            title,
            body,
            href: "/app/loans",
            sourceType: "loan_installment",
            sourceId: inst.id,
            alertKey: `app:upcoming:loan:${inst.id}:${day}`,
          })
        ) {
          apped += 1;
        }
      }
      if (loan.alertEmail) {
        if (
          await pushEmail({
            organizationId: loan.organizationId,
            kind: "upcoming",
            title,
            subject: `FinTrack — ${daysUntil === 0 ? "EMI due today" : "upcoming EMI"}: ${loan.name}`,
            message: body,
            sourceType: "loan_installment",
            sourceId: inst.id,
            alertKey: `email:upcoming:loan:${inst.id}:${day}`,
          })
        ) {
          emailed += 1;
        }
      }
    }
  }

  return { overdueFlipped, emailed, apped };
}

export async function listOpenDues(organizationId: string) {
  const today = startOfDay(new Date());
  await refreshOverdueStatuses(organizationId);

  const [bills, loans] = await Promise.all([
    prisma.recurringPaymentOccurrence.findMany({
      where: {
        status: { in: ["due", "overdue"] },
        rule: { organizationId, isActive: true },
      },
      include: { rule: { select: { id: true, name: true } } },
      orderBy: { dueDate: "asc" },
      take: 40,
    }),
    prisma.loanInstallment.findMany({
      where: {
        status: "unpaid",
        loan: { organizationId, status: "active" },
      },
      include: {
        loan: { select: { id: true, name: true, currency: true } },
      },
      orderBy: { dueDate: "asc" },
      take: 40,
    }),
  ]);

  const items = [
    ...bills.map((o) => {
      const due = startOfDay(o.dueDate);
      const daysUntil = differenceInCalendarDays(due, today);
      return {
        id: o.id,
        type: "bill" as const,
        name: o.rule.name,
        amountMinor: o.amountMinor,
        currency: o.currency,
        dueDate: o.dueDate.toISOString(),
        status: daysUntil < 0 || o.status === "overdue" ? "overdue" : "upcoming",
        daysUntil,
        href: "/app/bills",
      };
    }),
    ...loans.map((i) => {
      const due = startOfDay(i.dueDate);
      const daysUntil = differenceInCalendarDays(due, today);
      return {
        id: i.id,
        type: "loan" as const,
        name: `${i.loan.name} · EMI #${i.sequence}`,
        amountMinor: i.totalMinor,
        currency: i.loan.currency,
        dueDate: i.dueDate.toISOString(),
        status: daysUntil < 0 ? "overdue" : "upcoming",
        daysUntil,
        href: "/app/loans",
      };
    }),
  ].sort(
    (a, b) => new Date(a.dueDate).getTime() - new Date(b.dueDate).getTime(),
  );

  return items;
}
