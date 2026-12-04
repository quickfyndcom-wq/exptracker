import Link from "next/link";
import { BrandLogo } from "@/components/BrandLogo";

const UPDATED = "December 4, 2026";

export function PrivacyPolicyPage() {
  return (
    <div className="lp">
      <header className="lp-top">
        <div className="lp-wrap lp-top-inner">
          <Link href="/" className="lp-logo" aria-label="FinTrack">
            <BrandLogo priority />
          </Link>
          <nav className="lp-nav lp-nav-static" aria-label="Primary">
            <Link href="/landing">Home</Link>
            <Link href="/landing#pricing">Pricing</Link>
            <Link href="/app/login">Sign in</Link>
            <Link href="/landing#trial" className="lp-btn lp-btn-primary">
              Start trial
            </Link>
          </nav>
        </div>
      </header>

      <main className="lp-wrap lp-legal">
        <p className="lp-kicker">Legal</p>
        <h1>Privacy Policy</h1>
        <p className="lp-legal-meta">Last updated: {UPDATED}</p>
        <p>
          FinTrack (“we”, “us”, or “our”) provides a multi-wallet expense and
          finance tracker on the web and mobile. This Privacy Policy explains
          what information we collect, how we use it, and the choices you have.
        </p>

        <section>
          <h2>1. Who this applies to</h2>
          <p>
            This policy covers the FinTrack website, client dashboard, admin
            tools, and mobile apps that connect to FinTrack cloud services.
          </p>
        </section>

        <section>
          <h2>2. Information we collect</h2>
          <ul>
            <li>
              <strong>Account details</strong> — name, email address, password
              (stored as a secure hash), organization / household name, and
              country.
            </li>
            <li>
              <strong>Finance data you enter</strong> — wallets, balances,
              transactions, budgets, savings goals, bills, loans, credit cards,
              remittances, receipts/images you upload, and related notes.
            </li>
            <li>
              <strong>Subscription &amp; billing</strong> — plan status, trial
              dates, license keys, and payment references from our payment
              provider (we do not store full card numbers).
            </li>
            <li>
              <strong>Device &amp; usage</strong> — approximate device labels for
              license binding, sign-in timestamps, and basic technical logs
              needed to run and secure the service.
            </li>
            <li>
              <strong>Communications</strong> — emails we send you (invites,
              password resets, payment confirmations, bill due / overdue alerts)
              and messages you send us for support.
            </li>
          </ul>
        </section>

        <section>
          <h2>3. How we use information</h2>
          <ul>
            <li>Provide, sync, and improve the FinTrack product.</li>
            <li>Authenticate you and protect accounts (including Google sign-in when you choose it).</li>
            <li>Process trials, subscriptions, and receipts of payment.</li>
            <li>Send service emails you request or that are required for the product (alerts, security, billing).</li>
            <li>Detect abuse, debug outages, and meet legal obligations.</li>
          </ul>
          <p>We do not sell your personal or financial data.</p>
        </section>

        <section>
          <h2>4. Sharing with service providers</h2>
          <p>
            We use trusted processors who only handle data to provide FinTrack:
          </p>
          <ul>
            <li>
              <strong>Database / hosting</strong> — cloud database and
              application hosting for your account and finance records.
            </li>
            <li>
              <strong>Payments</strong> — Razorpay processes card and payment
              checkout; card data is handled by Razorpay under their policies.
            </li>
            <li>
              <strong>Email</strong> — Resend delivers transactional email.
            </li>
            <li>
              <strong>Receipt storage</strong> — ImageKit stores invoice /
              receipt images you upload.
            </li>
            <li>
              <strong>Authentication (optional)</strong> — Google / Firebase
              when you sign in with Google.
            </li>
          </ul>
          <p>
            We may disclose information if required by law, to protect rights
            and safety, or as part of a business transfer (with appropriate
            safeguards).
          </p>
        </section>

        <section>
          <h2>5. Mobile app</h2>
          <p>
            The FinTrack mobile app can store data on your device and optionally
            sync with your cloud account using a license key. Local device
            protections (PIN / biometrics) stay on your phone. Notification
            permission is used for bill and due reminders you enable.
          </p>
        </section>

        <section>
          <h2>6. Cookies and sessions</h2>
          <p>
            We use essential session cookies so you stay signed in to the
            dashboard. We do not use advertising cookies on the FinTrack
            product.
          </p>
        </section>

        <section>
          <h2>7. Data retention</h2>
          <p>
            We keep account and finance data while your organization is active.
            You may request deletion of your account data by contacting us. We
            may retain limited records (for example billing or security logs)
            where required by law or legitimate business needs.
          </p>
        </section>

        <section>
          <h2>8. Security</h2>
          <p>
            We use industry-standard measures such as encrypted transport
            (HTTPS), hashed passwords, and access controls. No method of
            transmission or storage is 100% secure; please use a strong unique
            password and protect your license key.
          </p>
        </section>

        <section>
          <h2>9. International use</h2>
          <p>
            FinTrack is built for multi-currency and multi-country use (including
            AED, USD, INR, and others). Your data may be processed in the
            regions where our infrastructure and providers operate.
          </p>
        </section>

        <section>
          <h2>10. Children</h2>
          <p>
            FinTrack is not directed to children under 16. We do not knowingly
            collect personal information from children.
          </p>
        </section>

        <section>
          <h2>11. Your choices</h2>
          <ul>
            <li>Update profile and password in Account settings.</li>
            <li>Turn bill/due email and in-app alerts on or off where offered.</li>
            <li>Disconnect Google or sign out at any time.</li>
            <li>Request access, correction, or deletion of your data by emailing us.</li>
          </ul>
        </section>

        <section>
          <h2>12. Changes</h2>
          <p>
            We may update this Privacy Policy from time to time. The “Last
            updated” date at the top will change when we do. Continued use of
            FinTrack after an update means you accept the revised policy.
          </p>
        </section>

        <section>
          <h2>13. Contact</h2>
          <p>
            Questions about privacy or data requests: email the address on your
            FinTrack organization profile, or contact us through the support
            channel listed on{" "}
            <a href="https://www.fintrack.site">www.fintrack.site</a> / your
            billing receipt.
          </p>
        </section>

        <p className="lp-legal-back">
          <Link href="/landing">← Back to FinTrack</Link>
        </p>
      </main>

      <footer className="lp-foot">
        <div className="lp-wrap lp-foot-inner">
          <Link href="/" className="lp-logo" aria-label="FinTrack">
            <BrandLogo />
          </Link>
          <Link href="/privacy">Privacy Policy</Link>
          <Link href="/landing#download">Download the app</Link>
          <Link href="/app/login">Sign in</Link>
        </div>
      </footer>
    </div>
  );
}
