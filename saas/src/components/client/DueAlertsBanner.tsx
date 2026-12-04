"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { formatMoney } from "@/lib/money";

type DueItem = {
  id: string;
  type: "bill" | "loan";
  name: string;
  amountMinor: number;
  currency: string;
  dueDate: string;
  status: "upcoming" | "overdue";
  daysUntil: number;
  href: string;
};

type Notif = {
  id: string;
  kind: string;
  title: string;
  body: string;
  href: string | null;
  readAt: string | null;
};

export function DueAlertsBanner() {
  const [dues, setDues] = useState<DueItem[]>([]);
  const [notifications, setNotifications] = useState<Notif[]>([]);
  const [unread, setUnread] = useState(0);

  useEffect(() => {
    void (async () => {
      try {
        const res = await fetch("/api/client/notifications?refresh=1");
        const data = await res.json();
        if (!res.ok) return;
        setDues(Array.isArray(data.dues) ? data.dues.slice(0, 6) : []);
        setNotifications(
          Array.isArray(data.notifications) ? data.notifications.slice(0, 5) : [],
        );
        setUnread(typeof data.unread === "number" ? data.unread : 0);
      } catch {
        /* ignore */
      }
    })();
  }, []);

  async function markRead() {
    const ids = notifications.filter((n) => !n.readAt).map((n) => n.id);
    if (ids.length === 0) return;
    await fetch("/api/client/notifications", {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ ids, read: true }),
    });
    setNotifications((prev) =>
      prev.map((n) => ({ ...n, readAt: n.readAt || new Date().toISOString() })),
    );
    setUnread(0);
  }

  if (dues.length === 0 && notifications.length === 0) return null;

  const overdue = dues.filter((d) => d.status === "overdue");
  const upcoming = dues.filter((d) => d.status === "upcoming");

  return (
    <section className="dash-dues fade-up">
      <div className="dash-dues-head">
        <div>
          <h2>Due alerts</h2>
          <p>
            {overdue.length > 0
              ? `${overdue.length} overdue`
              : "Nothing overdue"}
            {upcoming.length > 0 ? ` · ${upcoming.length} upcoming` : ""}
            {unread > 0 ? ` · ${unread} new` : ""}
          </p>
        </div>
        <div className="dash-dues-actions">
          {unread > 0 ? (
            <button type="button" className="btn btn-ghost" onClick={() => void markRead()}>
              Mark read
            </button>
          ) : null}
          <Link href="/app/bills" className="btn btn-secondary">
            Manage bills
          </Link>
        </div>
      </div>

      <div className="dash-dues-grid">
        {dues.map((d) => (
          <Link
            key={`${d.type}-${d.id}`}
            href={d.href}
            className={`dash-due-chip${d.status === "overdue" ? " is-overdue" : ""}`}
          >
            <span className="dash-due-status">
              {d.status === "overdue"
                ? "Overdue"
                : d.daysUntil === 0
                  ? "Today"
                  : `In ${d.daysUntil}d`}
            </span>
            <span className="dash-due-name">{d.name}</span>
            <span className="dash-due-amt">
              {formatMoney(d.amountMinor, d.currency)}
            </span>
          </Link>
        ))}
      </div>

      {notifications.length > 0 ? (
        <ul className="dash-dues-feed">
          {notifications.map((n) => (
            <li key={n.id} className={!n.readAt ? "is-new" : undefined}>
              <strong>{n.title}</strong>
              <span>{n.body}</span>
            </li>
          ))}
        </ul>
      ) : null}
    </section>
  );
}
