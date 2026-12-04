"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";

const links = [
  { href: "/app", label: "Overview" },
  { href: "/app/wallets", label: "Wallets" },
  { href: "/app/transactions", label: "History" },
  { href: "/app/income", label: "Income" },
  { href: "/app/salary", label: "Salary" },
  { href: "/app/remittances", label: "Remittances" },
  { href: "/app/budgets", label: "Budgets" },
  { href: "/app/savings", label: "Savings" },
  { href: "/app/planner", label: "Planner" },
  { href: "/app/bills", label: "Bills" },
  { href: "/app/calendar", label: "Calendar" },
  { href: "/app/debt", label: "Debt" },
  { href: "/app/loans", label: "Loans" },
  { href: "/app/credit-cards", label: "Cards" },
  { href: "/app/debts", label: "Borrowed" },
  { href: "/app/reports", label: "Reports" },
  { href: "/app/billing", label: "Billing" },
  { href: "/app/account", label: "Account" },
];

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
            <BrandLogo />
          </div>
          <div className="client-org">{orgName}</div>
        </div>

        <nav className="client-nav" aria-label="Main">
          {links.map((l) => {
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
                {l.label}
              </Link>
            );
          })}
        </nav>

        <div className="client-side-foot">
          <div className="client-user">{userName}</div>
          <button type="button" className="client-signout" onClick={() => void logout()}>
            Sign out
          </button>
        </div>
      </aside>

      <main className="client-main">{children}</main>
    </div>
  );
}
