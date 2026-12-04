"use client";

import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";

const tooltipStyle = {
  background: "#0d2421",
  border: "none",
  borderRadius: 12,
  color: "#fff",
  fontSize: 12,
};

export function TrendChart({
  data,
}: {
  data: { label: string; income: number; expense: number }[];
}) {
  return (
    <div className="h-[220px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <AreaChart data={data} margin={{ top: 10, right: 8, left: 0, bottom: 0 }}>
          <defs>
            <linearGradient id="inc" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#06b6d4" stopOpacity={0.45} />
              <stop offset="100%" stopColor="#06b6d4" stopOpacity={0.02} />
            </linearGradient>
            <linearGradient id="exp" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#f43f5e" stopOpacity={0.4} />
              <stop offset="100%" stopColor="#f43f5e" stopOpacity={0.02} />
            </linearGradient>
          </defs>
          <CartesianGrid stroke="rgba(16,34,31,0.06)" vertical={false} />
          <XAxis
            dataKey="label"
            tick={{ fill: "#5d736e", fontSize: 11 }}
            axisLine={false}
            tickLine={false}
          />
          <YAxis
            tick={{ fill: "#5d736e", fontSize: 11 }}
            axisLine={false}
            tickLine={false}
            width={42}
          />
          <Tooltip
            contentStyle={tooltipStyle}
            formatter={(value) => [
              `AED ${Number(value).toLocaleString("en-AE", {
                maximumFractionDigits: 2,
              })}`,
            ]}
          />
          <Area
            type="monotone"
            dataKey="income"
            name="Income"
            stroke="#0891b2"
            fill="url(#inc)"
            strokeWidth={2.5}
          />
          <Area
            type="monotone"
            dataKey="expense"
            name="Expense"
            stroke="#e11d48"
            fill="url(#exp)"
            strokeWidth={2.5}
          />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

export function CompareChart({
  data,
}: {
  data: { label: string; income: number; expense: number }[];
}) {
  return (
    <div className="h-[220px] w-full">
      <ResponsiveContainer width="100%" height="100%">
        <BarChart data={data} margin={{ top: 10, right: 8, left: 0, bottom: 0 }}>
          <CartesianGrid stroke="rgba(16,34,31,0.06)" vertical={false} />
          <XAxis
            dataKey="label"
            tick={{ fill: "#5d736e", fontSize: 11 }}
            axisLine={false}
            tickLine={false}
          />
          <YAxis
            tick={{ fill: "#5d736e", fontSize: 11 }}
            axisLine={false}
            tickLine={false}
            width={42}
          />
          <Tooltip contentStyle={tooltipStyle} />
          <Bar dataKey="income" name="Income" fill="#06b6d4" radius={[8, 8, 0, 0]} />
          <Bar dataKey="expense" name="Expense" fill="#f43f5e" radius={[8, 8, 0, 0]} />
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}

export function CategoryChart({
  data,
}: {
  data: { name: string; color: string; value: number }[];
}) {
  if (data.length === 0) {
    return (
      <div className="h-[220px] grid place-items-center text-sm text-[var(--muted)]">
        No expense categories in this period.
      </div>
    );
  }

  return (
    <div className="h-[220px] w-full grid md:grid-cols-[1.1fr_0.9fr] gap-2 items-center">
      <ResponsiveContainer width="100%" height="100%">
        <PieChart>
          <Pie
            data={data}
            dataKey="value"
            nameKey="name"
            innerRadius={48}
            outerRadius={78}
            paddingAngle={3}
          >
            {data.map((entry) => (
              <Cell key={entry.name} fill={entry.color} />
            ))}
          </Pie>
          <Tooltip
            contentStyle={tooltipStyle}
            formatter={(value) => [
              `AED ${Number(value).toLocaleString("en-AE", {
                maximumFractionDigits: 2,
              })}`,
            ]}
          />
        </PieChart>
      </ResponsiveContainer>
      <ul className="space-y-2 pr-2">
        {data.slice(0, 5).map((d) => (
          <li key={d.name} className="flex items-center justify-between gap-3 text-sm">
            <span className="flex items-center gap-2 min-w-0">
              <span
                className="h-2.5 w-2.5 rounded-full shrink-0"
                style={{ background: d.color }}
              />
              <span className="truncate font-semibold">{d.name}</span>
            </span>
            <span className="font-bold shrink-0">
              {d.value.toLocaleString("en-AE", { maximumFractionDigits: 0 })}
            </span>
          </li>
        ))}
      </ul>
    </div>
  );
}

export function WalletMixChart({
  data,
}: {
  data: { name: string; color: string; value: number }[];
}) {
  if (data.length === 0) {
    return (
      <div className="h-[220px] grid place-items-center text-sm text-[var(--muted)]">
        Add a wallet to see the mix.
      </div>
    );
  }

  const total = data.reduce((s, d) => s + d.value, 0);

  return (
    <div className="h-[220px] w-full grid md:grid-cols-[1fr_1fr] gap-2 items-center">
      <ResponsiveContainer width="100%" height="100%">
        <PieChart>
          <Pie
            data={data}
            dataKey="value"
            nameKey="name"
            innerRadius={46}
            outerRadius={74}
            paddingAngle={2}
          >
            {data.map((entry) => (
              <Cell key={entry.name} fill={entry.color} />
            ))}
          </Pie>
          <Tooltip
            contentStyle={tooltipStyle}
            formatter={(value) => [
              `AED ${Number(value).toLocaleString("en-AE", {
                maximumFractionDigits: 2,
              })}`,
            ]}
          />
        </PieChart>
      </ResponsiveContainer>
      <ul className="space-y-2 pr-2">
        {data.slice(0, 6).map((d) => {
          const pct = total > 0 ? Math.round((d.value / total) * 100) : 0;
          return (
            <li key={d.name} className="flex items-center justify-between gap-3 text-sm">
              <span className="flex items-center gap-2 min-w-0">
                <span
                  className="h-2.5 w-2.5 rounded-full shrink-0"
                  style={{ background: d.color }}
                />
                <span className="truncate font-semibold">{d.name}</span>
              </span>
              <span className="font-bold shrink-0 text-[var(--muted)]">{pct}%</span>
            </li>
          );
        })}
      </ul>
    </div>
  );
}
