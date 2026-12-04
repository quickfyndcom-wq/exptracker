import {
  eachDayOfInterval,
  eachMonthOfInterval,
  endOfDay,
  endOfMonth,
  endOfWeek,
  format,
  startOfDay,
  startOfMonth,
  startOfWeek,
  startOfYear,
  subDays,
} from "date-fns";

export type Period = "day" | "week" | "month" | "year";

export type DashTx = {
  id: string;
  type: string;
  amountMinor: number;
  currency: string;
  occurredAt: Date | string;
  merchant: string | null;
  description: string | null;
  paymentMethod: string | null;
  receiptUrl?: string | null;
  category: { id: string; name: string; colorHex: string; kind: string } | null;
  wallet: { id: string; name: string; bankName: string | null; colorHex: string } | null;
};

export function periodRange(period: Period, now = new Date()) {
  if (period === "day") {
    return { from: startOfDay(now), to: endOfDay(now) };
  }
  if (period === "week") {
    return {
      from: startOfWeek(now, { weekStartsOn: 1 }),
      to: endOfWeek(now, { weekStartsOn: 1 }),
    };
  }
  if (period === "month") {
    return { from: startOfMonth(now), to: endOfMonth(now) };
  }
  return { from: startOfYear(now), to: now };
}

export function buildTrend(txs: DashTx[], period: Period) {
  const now = new Date();
  if (period === "day") {
    const hours = Array.from({ length: 24 }, (_, h) => h);
    return hours.map((h) => {
      const label = `${String(h).padStart(2, "0")}:00`;
      let income = 0;
      let expense = 0;
      for (const tx of txs) {
        const d = new Date(tx.occurredAt);
        if (d.getHours() !== h) continue;
        if (tx.type === "income") income += tx.amountMinor;
        if (tx.type === "expense") expense += tx.amountMinor;
      }
      return {
        label,
        income: income / 100,
        expense: expense / 100,
      };
    });
  }

  if (period === "week" || period === "month") {
    const { from, to } = periodRange(period, now);
    const days = eachDayOfInterval({ start: from, end: to > now ? now : to });
    return days.map((day) => {
      const key = format(day, "yyyy-MM-dd");
      let income = 0;
      let expense = 0;
      for (const tx of txs) {
        if (format(new Date(tx.occurredAt), "yyyy-MM-dd") !== key) continue;
        if (tx.type === "income") income += tx.amountMinor;
        if (tx.type === "expense") expense += tx.amountMinor;
      }
      return {
        label: format(day, period === "week" ? "EEE" : "d"),
        income: income / 100,
        expense: expense / 100,
      };
    });
  }

  const months = eachMonthOfInterval({
    start: startOfYear(now),
    end: startOfMonth(now),
  });
  return months.map((month) => {
    const key = format(month, "yyyy-MM");
    let income = 0;
    let expense = 0;
    for (const tx of txs) {
      if (format(new Date(tx.occurredAt), "yyyy-MM") !== key) continue;
      if (tx.type === "income") income += tx.amountMinor;
      if (tx.type === "expense") expense += tx.amountMinor;
    }
    return {
      label: format(month, "MMM"),
      income: income / 100,
      expense: expense / 100,
    };
  });
}

export function buildCategorySpend(txs: DashTx[]) {
  const map = new Map<string, { name: string; color: string; value: number }>();
  for (const tx of txs) {
    if (tx.type !== "expense") continue;
    const name = tx.category?.name ?? "Uncategorized";
    const fallback = ["#06b6d4", "#f43f5e", "#f59e0b", "#8b5cf6", "#10b981", "#3b82f6"];
    const color =
      tx.category?.colorHex ??
      fallback[Math.abs(name.split("").reduce((a, c) => a + c.charCodeAt(0), 0)) % fallback.length];
    const prev = map.get(name) ?? { name, color, value: 0 };
    prev.value += tx.amountMinor / 100;
    map.set(name, prev);
  }
  return [...map.values()].sort((a, b) => b.value - a.value);
}

export function groupHistory(txs: DashTx[]) {
  const groups = new Map<string, DashTx[]>();
  const sorted = [...txs].sort(
    (a, b) =>
      new Date(b.occurredAt).getTime() - new Date(a.occurredAt).getTime(),
  );
  for (const tx of sorted) {
    const key = format(new Date(tx.occurredAt), "EEEE, d MMM yyyy");
    const list = groups.get(key) ?? [];
    list.push(tx);
    groups.set(key, list);
  }
  return [...groups.entries()].map(([dateLabel, items]) => ({
    dateLabel,
    items,
  }));
}

export function sumByType(txs: DashTx[], type: "income" | "expense") {
  return txs
    .filter((t) => t.type === type)
    .reduce((sum, t) => sum + t.amountMinor, 0);
}

export function lastNDaysRange(days: number) {
  const to = endOfDay(new Date());
  const from = startOfDay(subDays(to, days - 1));
  return { from, to };
}
