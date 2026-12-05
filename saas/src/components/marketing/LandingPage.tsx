"use client";

import Image from "next/image";
import Link from "next/link";
import { FormEvent, useState } from "react";
import { useRouter } from "next/navigation";
import { BrandLogo } from "@/components/BrandLogo";
import { Reveal } from "@/components/marketing/Reveal";
import {
  IconAndroid,
  IconApple,
  IconBills,
  IconBudget,
  IconCalendar,
  IconCheck,
  IconDebt,
  IconDevices,
  IconDownload,
  IconIncome,
  IconLock,
  IconPlanner,
  IconRemit,
  IconReports,
  IconSavings,
  IconTransfer,
  IconWallet,
} from "@/components/marketing/LandingIcons";
import { androidAppUrl, iosAppUrl } from "@/lib/app-downloads";

const FEATURE_CHIPS = [
  "Multi-wallet",
  "AED · USD · INR+",
  "Salary confirm",
  "Budgets",
  "Savings goals",
  "Loans & EMI",
  "Credit cards",
  "Remittances",
  "Recurring bills",
  "Month planner",
  "Reports",
  "Web + mobile",
];

const FEATURES = [
  {
    title: "Multi-wallet money",
    detail:
      "Banks, cash, salary, cards, and digital wallets — AED, USD, INR, EUR, GBP, Gulf currencies, and more.",
    Icon: IconWallet,
    tone: "mint",
  },
  {
    title: "Transfers & FX",
    detail:
      "Move money same-currency or cross-currency (including USD), with optional fees tracked.",
    Icon: IconTransfer,
    tone: "sky",
  },
  {
    title: "Income & salary",
    detail: "Standing sources and salary schedules. Confirm payday when money lands.",
    Icon: IconIncome,
    tone: "gold",
  },
  {
    title: "Budgets that warn you",
    detail: "Monthly limits with alerts at 75% · 90% · 100%.",
    Icon: IconBudget,
    tone: "coral",
  },
  {
    title: "Savings goals",
    detail: "Park money toward goals without double-counting bank balances.",
    Icon: IconSavings,
    tone: "violet",
  },
  {
    title: "Debt hub",
    detail: "Loans with EMI, credit cards, borrowed & lent, avalanche / snowball plans.",
    Icon: IconDebt,
    tone: "rose",
  },
  {
    title: "Family remittances",
    detail: "UAE → India transfers with send, receive, FX rate, fees, and history.",
    Icon: IconRemit,
    tone: "blue",
  },
  {
    title: "Bills & recurring",
    detail: "Recurring rules, due occurrences, confirm when paid.",
    Icon: IconBills,
    tone: "orange",
  },
  {
    title: "Month planner",
    detail: "Allocate income across fixed, variable, and savings.",
    Icon: IconPlanner,
    tone: "teal",
  },
  {
    title: "Calendar & dues",
    detail: "Day picker for bills, expected salary, and loan EMIs.",
    Icon: IconCalendar,
    tone: "mint",
  },
  {
    title: "Reports & export",
    detail: "Cash-flow charts and CSV export from the web dashboard.",
    Icon: IconReports,
    tone: "sky",
  },
  {
    title: "Web + mobile",
    detail: "Dashboard online and sync into Android / iOS with a license key.",
    Icon: IconDevices,
    tone: "violet",
  },
  {
    title: "Private by design",
    detail: "Manual tracking only. PIN and biometrics stay on the phone.",
    Icon: IconLock,
    tone: "ink",
  },
];

const STEPS = [
  {
    n: "01",
    title: "Create your account",
    detail: "Org name, email, password. Instant 7-day trial.",
    tone: "mint",
  },
  {
    n: "02",
    title: "Add wallets & money",
    detail: "Income, expenses, budgets, loans, remittances, bills.",
    tone: "sky",
  },
  {
    n: "03",
    title: "Connect the phone app",
    detail: "Use your license key under Profile → Cloud.",
    tone: "violet",
  },
  {
    n: "04",
    title: "Continue after trial",
    detail: "Day 8 onward: Free (limited) or Starter / Pro / Business.",
    tone: "coral",
  },
];

export function LandingPage() {
  const router = useRouter();
  const androidUrl = androidAppUrl();
  const iosUrl = iosAppUrl();
  const [menuOpen, setMenuOpen] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [form, setForm] = useState({
    organizationName: "",
    name: "",
    email: "",
    password: "",
    country: "AE",
  });

  function closeMenu() {
    setMenuOpen(false);
  }

  async function onTrial(e: FormEvent) {
    e.preventDefault();
    setSaving(true);
    setError(null);
    try {
      const res = await fetch("/api/public/trial-signup", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(form),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "Signup failed");
      if (data.licenseKey) {
        try {
          sessionStorage.setItem("fintrack_trial_license", data.licenseKey);
        } catch {
          /* ignore */
        }
      }
      router.push("/app");
      router.refresh();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Signup failed");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="lp">
      <header className="lp-top">
        <div className="lp-wrap lp-top-inner">
          <a href="#top" className="lp-logo" aria-label="FinTrack" onClick={closeMenu}>
            <BrandLogo priority />
          </a>

          <div className="lp-top-actions">
            <a href="#trial" className="lp-btn lp-btn-primary lp-top-cta" onClick={closeMenu}>
              Start trial
            </a>
            <button
              type="button"
              className={`lp-menu-btn${menuOpen ? " is-open" : ""}`}
              aria-label={menuOpen ? "Close menu" : "Open menu"}
              aria-expanded={menuOpen}
              aria-controls="lp-nav"
              onClick={() => setMenuOpen((v) => !v)}
            >
              <span />
              <span />
              <span />
            </button>
          </div>

          <nav
            id="lp-nav"
            className={`lp-nav${menuOpen ? " is-open" : ""}`}
            aria-label="Primary"
          >
            <a href="#features" onClick={closeMenu}>
              Features
            </a>
            <a href="#how" onClick={closeMenu}>
              How it works
            </a>
            <a href="#download" onClick={closeMenu}>
              Get the app
            </a>
            <a href="#pricing" onClick={closeMenu}>
              Pricing
            </a>
            <Link href="/app/login" className="lp-nav-link" onClick={closeMenu}>
              Sign in
            </Link>
            <a
              href="#trial"
              className="lp-btn lp-btn-primary lp-nav-cta"
              onClick={closeMenu}
            >
              Start trial
            </a>
          </nav>
        </div>
      </header>

      <main id="top">
        <section className="lp-hero">
          <div className="lp-wrap lp-hero-grid">
            <div className="lp-hero-copy">
              <p className="lp-badge">AED · USD · INR &amp; more · Web + mobile</p>
              <h1 className="lp-brand">FinTrack</h1>
              <p className="lp-headline">
                Money across wallets, countries, and family — finally clear.
              </p>
              <p className="lp-lead">
                Multi-wallet finance for real life. Start a{" "}
                <strong>7-day free trial</strong>, then{" "}
                <strong>AED 29 / month</strong>.
              </p>
              <div className="lp-hero-actions">
                <a href="#trial" className="lp-btn lp-btn-light">
                  Start 7-day trial
                </a>
                <a href="#download" className="lp-btn lp-btn-outline">
                  <IconDownload size={16} /> Download the app
                </a>
              </div>
              <ul className="lp-checks">
                <li>
                  <IconCheck className="lp-check" /> No card needed
                </li>
                <li>
                  <IconCheck className="lp-check" /> Dashboard + app sync
                </li>
                <li>
                  <IconCheck className="lp-check" /> AED 29/mo after trial
                </li>
              </ul>
            </div>

            <div className="lp-hero-visual">
              <div className="lp-hero-frame">
                <Image
                  src="/marketing/hero-devices.jpg"
                  alt="FinTrack on phone and laptop"
                  width={960}
                  height={640}
                  priority
                  className="lp-hero-img"
                />
              </div>
              <div className="lp-stat lp-stat-a">
                <span>Currencies</span>
                <strong>USD · AED · INR+</strong>
              </div>
              <div className="lp-stat lp-stat-b">
                <span>Billing</span>
                <strong>Razorpay</strong>
              </div>
              <div className="lp-stat lp-stat-c">
                <span>Access</span>
                <strong>Web + mobile</strong>
              </div>
            </div>
          </div>
        </section>

        <div className="lp-marquee" aria-label="Features">
          <div className="lp-marquee-track">
            {[...FEATURE_CHIPS, ...FEATURE_CHIPS].map((label, i) => (
              <span key={`${label}-${i}`} className="lp-chip">
                {label}
              </span>
            ))}
          </div>
        </div>

        <section className="lp-wrap lp-stats">
          <Reveal className="lp-stat-card c-teal">
            <strong>7 days</strong>
            <span>Free trial</span>
          </Reveal>
          <Reveal className="lp-stat-card c-blue" delay={60}>
            <strong>AED 29</strong>
            <span>Per month after</span>
          </Reveal>
          <Reveal className="lp-stat-card c-pink" delay={120}>
            <strong>13+</strong>
            <span>Finance modules</span>
          </Reveal>
          <Reveal className="lp-stat-card c-amber" delay={180}>
            <strong>USD · AED · INR+</strong>
            <span>Multi-currency wallets</span>
          </Reveal>
        </section>

        <section id="features" className="lp-wrap lp-section">
          <Reveal className="lp-section-head">
            <p className="lp-kicker">Features</p>
            <h2>Everything for real multi-wallet life</h2>
            <p>
              Track money in AED, USD, INR, EUR, GBP, and Gulf currencies —
              wallets, salary, budgets, debt, remittances, bills, planner, reports
              on web and mobile.
            </p>
          </Reveal>
          <div className="lp-features">
            {FEATURES.map((f, i) => (
              <Reveal
                key={f.title}
                as="article"
                className={`lp-feature tone-${f.tone}`}
                delay={(i % 4) * 50}
              >
                <span className="lp-feature-icon">
                  <f.Icon size={20} />
                </span>
                <h3>{f.title}</h3>
                <p>{f.detail}</p>
              </Reveal>
            ))}
          </div>
        </section>

        <section className="lp-wrap lp-show">
          <Reveal className="lp-show-card">
            <Image
              src="/marketing/budget.jpg"
              alt="Budgets and savings"
              width={640}
              height={640}
              className="lp-show-img"
            />
            <div>
              <p className="lp-kicker">Plan</p>
              <h2>Budgets, savings, and a month planner</h2>
              <p>
                Set limits, watch utilization, park savings goals, and allocate the
                month before it runs away.
              </p>
            </div>
          </Reveal>
          <Reveal className="lp-show-card reverse" delay={80}>
            <Image
              src="/marketing/remit.jpg"
              alt="Remittance UAE to India"
              width={640}
              height={640}
              className="lp-show-img"
            />
            <div>
              <p className="lp-kicker">Family & debt</p>
              <h2>Remittances, loans, cards, and personal debts</h2>
              <p>
                Log family support with rate and fee. Track EMI principal vs interest
                and keep borrowed money visible.
              </p>
            </div>
          </Reveal>
        </section>

        <section id="how" className="lp-wrap lp-section">
          <Reveal className="lp-section-head">
            <p className="lp-kicker">How it works</p>
            <h2>From signup to synced phone in four steps</h2>
          </Reveal>
          <div className="lp-steps">
            {STEPS.map((s, i) => (
              <Reveal
                key={s.n}
                as="article"
                className={`lp-step tone-${s.tone}`}
                delay={i * 70}
              >
                <span>{s.n}</span>
                <h3>{s.title}</h3>
                <p>{s.detail}</p>
              </Reveal>
            ))}
          </div>
        </section>

        <section id="download" className="lp-wrap lp-section">
          <Reveal className="lp-download">
            <div className="lp-download-copy">
              <p className="lp-kicker">Mobile app</p>
              <h2>Download FinTrack for your phone</h2>
              <p>
                Track wallets, bills, and remittances on the go. Sign up on the web,
                then open the app and paste your license key under{" "}
                <strong>Profile → Cloud</strong>.
              </p>
              <ul className="lp-checks dark">
                <li>
                  <IconCheck className="lp-check" /> Android APK ready to install
                </li>
                <li>
                  <IconCheck className="lp-check" /> iOS when your store link is live
                </li>
                <li>
                  <IconCheck className="lp-check" /> Same modules as the web dashboard
                </li>
              </ul>
              <div className="lp-download-actions">
                <a
                  href={androidUrl}
                  className="lp-store lp-store-android"
                  download={
                    androidUrl.includes(".apk") ? "fintrack.apk" : undefined
                  }
                  target={androidUrl.startsWith("http") ? "_blank" : undefined}
                  rel={androidUrl.startsWith("http") ? "noreferrer" : undefined}
                >
                  <IconAndroid size={28} />
                  <span>
                    <small>Download for</small>
                    <strong>Android (APK)</strong>
                  </span>
                </a>
                {iosUrl ? (
                  <a
                    href={iosUrl}
                    className="lp-store lp-store-ios"
                    target="_blank"
                    rel="noreferrer"
                  >
                    <IconApple size={28} />
                    <span>
                      <small>Download on the</small>
                      <strong>App Store</strong>
                    </span>
                  </a>
                ) : (
                  <span className="lp-store lp-store-ios is-soon" aria-disabled>
                    <IconApple size={28} />
                    <span>
                      <small>iPhone &amp; iPad</small>
                      <strong>Coming soon</strong>
                    </span>
                  </span>
                )}
              </div>
              <p className="lp-download-note">
                After install: open FinTrack → Profile → Cloud → paste the license
                key from your trial or billing page.
              </p>
            </div>
            <div className="lp-download-visual" aria-hidden>
              <div className="lp-download-phone">
                <Image
                  src="/marketing/hero-devices.jpg"
                  alt=""
                  width={720}
                  height={480}
                  className="lp-download-img"
                />
              </div>
            </div>
          </Reveal>
        </section>

        <section id="pricing" className="lp-wrap lp-section">
          <Reveal className="lp-section-head">
            <p className="lp-kicker">Pricing</p>
            <h2>Free forever · 7-day full trial · 3 paid plans</h2>
            <p>
              Limited Free always available. New accounts get 7 days of full
              features, then stay on Free or upgrade to Starter, Pro, or Business.
            </p>
          </Reveal>
          <div className="lp-prices">
            <Reveal as="article" className="lp-price">
              <p className="lp-price-label">Free</p>
              <h3>
                <em>0</em> AED
              </h3>
              <p className="lp-price-note">Forever · limited</p>
              <ul>
                <li>Up to 3 wallets</li>
                <li>Expenses, income, cash</li>
                <li>1 budget · 1 savings goal</li>
                <li>No AI / remittance / debt hub</li>
              </ul>
              <a href="#trial" className="lp-btn lp-btn-ghost">
                Start with trial
              </a>
            </Reveal>
            <Reveal as="article" className="lp-price" delay={40}>
              <p className="lp-price-label">Trial</p>
              <h3>
                <em>0</em> AED
              </h3>
              <p className="lp-price-note">7 days · full access</p>
              <ul>
                <li>All modules unlocked</li>
                <li>AI · splits · remittances</li>
                <li>Web + mobile license</li>
                <li>No card required</li>
              </ul>
              <a href="#trial" className="lp-btn lp-btn-ghost">
                Start 7-day trial
              </a>
            </Reveal>
            <Reveal as="article" className="lp-price" delay={80}>
              <p className="lp-price-label">Starter</p>
              <h3>
                <em>29</em> AED / mo
              </h3>
              <p className="lp-price-note">Personal finance · yearly from 313.20</p>
              <ul>
                <li>Unlimited wallets</li>
                <li>Loans, cards, bills</li>
                <li>Reports &amp; cloud sync</li>
                <li>Up to 2 devices</li>
              </ul>
              <a href="/checkout?cycle=monthly&plan=starter" className="lp-btn lp-btn-ghost">
                Choose Starter
              </a>
            </Reveal>
            <Reveal as="article" className="lp-price hot" delay={120}>
              <p className="lp-price-badge">Popular</p>
              <p className="lp-price-label">Pro</p>
              <h3>
                <em>49</em> AED / mo
              </h3>
              <p className="lp-price-note">AI + remittances + splits</p>
              <ul>
                <li>Everything in Starter</li>
                <li>AI autofill &amp; FX tips</li>
                <li>Family remittances &amp; splits</li>
                <li>Debt hub · planner</li>
              </ul>
              <a href="/checkout?cycle=monthly&plan=pro" className="lp-btn lp-btn-primary">
                Choose Pro
              </a>
            </Reveal>
            <Reveal as="article" className="lp-price best" delay={160}>
              <p className="lp-price-badge alt">Teams</p>
              <p className="lp-price-label">Business</p>
              <h3>
                <em>99</em> AED / mo
              </h3>
              <p className="lp-price-note">Multi-user · up to 25 seats</p>
              <ul>
                <li>Everything in Pro</li>
                <li>Multi-user org access</li>
                <li>Up to 50 devices</li>
                <li>Priority support</li>
              </ul>
              <a href="/checkout?cycle=monthly&plan=business" className="lp-btn lp-btn-primary">
                Choose Business
              </a>
            </Reveal>
          </div>
        </section>

        <section id="trial" className="lp-wrap lp-section">
          <Reveal className="lp-trial">
            <div>
              <p className="lp-kicker light">Get started</p>
              <h2>Create your account · 7-day trial</h2>
              <p>
                No card required. Full features for 7 days, then Free (limited)
                or upgrade — Starter <strong>AED 29</strong>, Pro{" "}
                <strong>AED 49</strong>, Business <strong>AED 99</strong> / month.
              </p>
              <ul className="lp-checks light">
                <li>
                  <IconCheck className="lp-check" /> Instant dashboard access
                </li>
                <li>
                  <IconCheck className="lp-check" /> License key for mobile
                </li>
                <li>
                  <IconCheck className="lp-check" /> Same modules as the phone app
                </li>
              </ul>
            </div>
            <form className="lp-form" onSubmit={onTrial}>
              {error ? <p className="lp-error">{error}</p> : null}
              <label>
                <span>Organization / household</span>
                <input
                  required
                  value={form.organizationName}
                  onChange={(e) =>
                    setForm({ ...form, organizationName: e.target.value })
                  }
                />
              </label>
              <label>
                <span>Your name</span>
                <input
                  required
                  value={form.name}
                  onChange={(e) => setForm({ ...form, name: e.target.value })}
                />
              </label>
              <label>
                <span>Email</span>
                <input
                  type="email"
                  required
                  autoComplete="email"
                  value={form.email}
                  onChange={(e) => setForm({ ...form, email: e.target.value })}
                />
              </label>
              <label>
                <span>Password (min 6)</span>
                <input
                  type="password"
                  required
                  minLength={6}
                  autoComplete="new-password"
                  value={form.password}
                  onChange={(e) => setForm({ ...form, password: e.target.value })}
                />
              </label>
              <label>
                <span>Country</span>
                <select
                  value={form.country}
                  onChange={(e) => setForm({ ...form, country: e.target.value })}
                >
                  <option value="AE">United Arab Emirates</option>
                  <option value="IN">India</option>
                  <option value="SA">Saudi Arabia</option>
                  <option value="QA">Qatar</option>
                  <option value="OTHER">Other</option>
                </select>
              </label>
              <button type="submit" className="lp-btn lp-btn-primary" disabled={saving}>
                {saving ? "Creating…" : "Start 7-day trial"}
              </button>
              <p className="lp-form-note">
                Already registered? <Link href="/app/login">Sign in</Link>
              </p>
            </form>
          </Reveal>
        </section>
      </main>

      <footer className="lp-foot">
        <div className="lp-wrap lp-foot-inner">
          <span className="lp-logo" aria-label="FinTrack">
            <BrandLogo />
          </span>
          <span>7-day full trial · then Free or Starter / Pro / Business</span>
          <a href="#download">Download the app</a>
          <Link href="/privacy">Privacy Policy</Link>
          <Link href="/login">Admin</Link>
        </div>
      </footer>
    </div>
  );
}
