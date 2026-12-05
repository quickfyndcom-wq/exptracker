"use client";

import { useState } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";
import { TrialAccessBanner } from "@/components/client/TrialAccessBanner";

type NavItem = { href: string; label: string; icon: string };

const groups: { title: string; items: NavItem[] }[] = [
  {
    title: "Home",
    items: [
      { href: "/app", label: "Overview", icon: "home" },
      { href: "/app/wallets", label: "Wallets", icon: "wallet" },
      { href: "/app/transactions", label: "History", icon: "list" },
      { href: "/app/reports", label: "Reports", icon: "chart" },
    ],
  },
  {
    title: "Money in / out",
    items: [
      { href: "/app/income", label: "Income", icon: "income" },
      { href: "/app/salary", label: "Salary", icon: "salary" },
      { href: "/app/remittances", label: "Family support", icon: "heart" },
      { href: "/app/bills", label: "Bills", icon: "bill" },
    ],
  },
  {
    title: "Plan",
    items: [
      { href: "/app/budgets", label: "Budgets", icon: "budget" },
      { href: "/app/savings", label: "Savings", icon: "piggy" },
      { href: "/app/planner", label: "Planner", icon: "plan" },
      { href: "/app/calendar", label: "Calendar", icon: "cal" },
    ],
  },
  {
    title: "Debt",
    items: [
      { href: "/app/debt", label: "Debt hub", icon: "debt" },
      { href: "/app/loans", label: "Loans", icon: "loan" },
      { href: "/app/credit-cards", label: "Cards", icon: "card" },
      { href: "/app/debts", label: "Borrowed", icon: "hand" },
      { href: "/app/splits", label: "Split bills", icon: "heart" },
    ],
  },
  {
    title: "Account",
    items: [
      { href: "/app/billing", label: "Billing", icon: "billing" },
      { href: "/app/account", label: "Settings", icon: "user" },
    ],
  },
];

function NavIcon({ name }: { name: string }) {
  const common = {
    width: 18,
    height: 18,
    viewBox: "0 0 24 24",
    fill: "none",
    stroke: "currentColor",
    strokeWidth: 1.8,
    strokeLinecap: "round" as const,
    strokeLinejoin: "round" as const,
    "aria-hidden": true as const,
  };
  switch (name) {
    case "home":
      return (
        <svg {...common}>
          <path d="M4 10.5 12 4l8 6.5V20a1 1 0 0 1-1 1h-5v-6H10v6H5a1 1 0 0 1-1-1v-9.5Z" />
        </svg>
      );
    case "wallet":
      return (
        <svg {...common}>
          <rect x="3" y="6" width="18" height="13" rx="2.5" />
          <path d="M3 10h18" />
          <circle cx="16.5" cy="14.5" r="1.2" fill="currentColor" stroke="none" />
        </svg>
      );
    case "list":
      return (
        <svg {...common}>
          <path d="M8 7h12M8 12h12M8 17h12M4 7h.01M4 12h.01M4 17h.01" />
        </svg>
      );
    case "chart":
      return (
        <svg {...common}>
          <path d="M4 19V9M10 19V5M16 19v-7M22 19H2" />
        </svg>
      );
    case "income":
      return (
        <svg {...common}>
          <path d="M12 19V5M7 10l5-5 5 5" />
        </svg>
      );
    case "salary":
      return (
        <svg {...common}>
          <circle cx="12" cy="12" r="8" />
          <path d="M12 8v8M9.5 10.5c.6-1 1.5-1.5 2.5-1.5s2 .6 2 1.7c0 2.3-4.5 1.2-4.5 3.6 0 1.1.9 1.7 2 1.7s1.9-.5 2.4-1.4" />
        </svg>
      );
    case "heart":
      return (
        <svg {...common}>
          <path d="M12 20s-7-4.4-7-9.2A3.8 3.8 0 0 1 12 8a3.8 3.8 0 0 1 7 2.8C19 15.6 12 20 12 20Z" />
        </svg>
      );
    case "bill":
      return (
        <svg {...common}>
          <path d="M7 3h10v18l-2-1.2L13 21l-2-1.2L9 21l-2-1.2V3Z" />
          <path d="M10 8h4M10 12h4M10 16h2" />
        </svg>
      );
    case "budget":
      return (
        <svg {...common}>
          <circle cx="12" cy="12" r="8" />
          <path d="M12 8v4l3 2" />
        </svg>
      );
    case "piggy":
      return (
        <svg {...common}>
          <path d="M5 12c0-3.5 3-6 7-6 3.2 0 5.6 1.4 6.6 3.5L21 11v3h-1.2c-.4 1.4-1.4 2.5-2.8 3.2V19h-3v-1.2c-.6.1-1.3.2-2 .2-1.2 0-2.3-.2-3.3-.6L7 19v-2.2C5.8 15.8 5 14 5 12Z" />
          <circle cx="15.5" cy="11.5" r="0.9" fill="currentColor" stroke="none" />
        </svg>
      );
    case "plan":
      return (
        <svg {...common}>
          <path d="M4 6h16M4 12h10M4 18h13" />
        </svg>
      );
    case "cal":
      return (
        <svg {...common}>
          <rect x="4" y="5" width="16" height="15" rx="2" />
          <path d="M8 3v4M16 3v4M4 10h16" />
        </svg>
      );
    case "debt":
      return (
        <svg {...common}>
          <path d="M12 3v18M7 8h8a3 3 0 0 1 0 6H9a3 3 0 0 0 0 6h9" />
        </svg>
      );
    case "loan":
      return (
        <svg {...common}>
          <path d="M3 10h18v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-8Z" />
          <path d="M7 10V7a5 5 0 0 1 10 0v3" />
        </svg>
      );
    case "card":
      return (
        <svg {...common}>
          <rect x="3" y="6" width="18" height="12" rx="2" />
          <path d="M3 10h18M7 14h4" />
        </svg>
      );
    case "hand":
      return (
        <svg {...common}>
          <path d="M8 13V7.5a1.5 1.5 0 0 1 3 0V12M11 11.5V6.5a1.5 1.5 0 0 1 3 0V12M14 11V7.5a1.5 1.5 0 0 1 3 0V14c0 3.5-2.5 6-6 6h-1c-3 0-5-2-5-5v-3.5a1.5 1.5 0 0 1 3 0V13" />
        </svg>
      );
    case "billing":
      return (
        <svg {...common}>
          <rect x="3" y="5" width="18" height="14" rx="2" />
          <path d="M3 10h18M8 14h3" />
        </svg>
      );
    default:
      return (
        <svg {...common}>
          <circle cx="12" cy="8" r="3.5" />
          <path d="M5 19c1.5-3 4-4.5 7-4.5S17.5 16 19 19" />
        </svg>
      );
  }
}

export function ClientShell({
  children,
  userName,
  orgName,
}: {
  children: React.ReactNode;
  userName: string;
  orgName: string;
}) {
  const pathname = usePathname();
  const router = useRouter();
  const [trialLocked, setTrialLocked] = useState(false);

  async function logout() {
    await fetch("/api/auth/client-logout", { method: "POST" });
    router.push("/app/login");
    router.refresh();
  }

  return (
    <div className="client-app">
      <aside className="client-sidebar">
        <div className="client-side-top">
          <div className="client-product" aria-label="FinTrack">
            <BrandLogo onDark />
          </div>
          <div className="client-org">{orgName}</div>
        </div>

        <nav className="client-nav" aria-label="Main">
          {groups.map((group) => (
            <div key={group.title} className="client-nav-group">
              <p className="client-nav-label">{group.title}</p>
              {group.items.map((l) => {
                const active =
                  l.href === "/app"
                    ? pathname === "/app"
                    : pathname === l.href || pathname.startsWith(`${l.href}/`);
                return (
                  <Link
                    key={l.href}
                    href={l.href}
                    className={`client-nav-link${active ? " is-active" : ""}`}
                  >
                    <span className="client-nav-ico">
                      <NavIcon name={l.icon} />
                    </span>
                    <span>{l.label}</span>
                  </Link>
                );
              })}
            </div>
          ))}
        </nav>

        <div className="client-side-foot">
          <div className="client-user-chip">
            <span className="client-user-avatar" aria-hidden>
              {(userName.trim()[0] || "U").toUpperCase()}
            </span>
            <div className="min-w-0">
              <div className="client-user">{userName}</div>
              <button
                type="button"
                className="client-signout"
                onClick={() => void logout()}
              >
                Sign out
              </button>
            </div>
          </div>
        </div>
      </aside>

      <main className="client-main">
        <TrialAccessBanner onLockChange={setTrialLocked} />
        {trialLocked ? null : children}
      </main>
    </div>
  );
}
