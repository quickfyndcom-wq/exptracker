/** Canonical FinTrack commercial packaging — keep in sync with Flutter `plan_catalog.dart`. */

export const TRIAL_DAYS = 7;

export type PlanCode = "free" | "trial" | "starter" | "pro" | "business";

export const PLAN_FEATURES = {
  free: [
    "wallets_3",
    "expense",
    "income",
    "cash",
    "transfer_same_currency",
    "budget_1",
    "savings_1",
    "pin_privacy",
    "local_backup",
  ],
  trial: [
    "all_features",
    "ai",
    "remittances",
    "loans",
    "debt_hub",
    "splits",
    "reports",
    "cloud_sync",
    "due_alerts",
  ],
  starter: [
    "unlimited_wallets",
    "expense",
    "income",
    "cash",
    "transfers_fx",
    "budgets",
    "savings",
    "bills",
    "loans",
    "credit_cards",
    "personal_debts",
    "reports",
    "cloud_sync",
    "due_alerts",
  ],
  pro: [
    "everything_starter",
    "ai",
    "remittances",
    "splits",
    "debt_hub",
    "planner",
    "multi_currency",
    "priority_email",
  ],
  business: [
    "everything_pro",
    "multi_user",
    "more_devices",
    "priority_support",
    "admin_tools",
  ],
} as const;

export const PLAN_DEFS = [
  {
    code: "free" as const,
    name: "Free",
    description:
      "Limited forever — daily tracking for wallets, expenses, cash. Upgrade anytime.",
    priceMonthly: 0,
    priceYearly: 0,
    priceTwoYear: 0,
    currency: "AED",
    maxUsers: 1,
    maxDevices: 1,
    trialDays: 0,
    isTrial: false,
    featuresJson: JSON.stringify(PLAN_FEATURES.free),
  },
  {
    code: "trial" as const,
    name: "Trial",
    description: `${TRIAL_DAYS}-day full access — then Free (limited) or subscribe.`,
    priceMonthly: 0,
    priceYearly: 0,
    priceTwoYear: 0,
    currency: "AED",
    maxUsers: 1,
    maxDevices: 2,
    trialDays: TRIAL_DAYS,
    isTrial: true,
    featuresJson: JSON.stringify(PLAN_FEATURES.trial),
  },
  {
    code: "starter" as const,
    name: "Starter",
    description:
      "AED 29/mo · yearly AED 313.20 (10% off) · 2 years AED 522 (25% off)",
    priceMonthly: 29,
    priceYearly: 313.2,
    priceTwoYear: 522,
    currency: "AED",
    maxUsers: 1,
    maxDevices: 2,
    trialDays: 0,
    isTrial: false,
    featuresJson: JSON.stringify(PLAN_FEATURES.starter),
  },
  {
    code: "pro" as const,
    name: "Pro",
    description:
      "AED 49/mo · AI, remittances, splits, debt hub · yearly AED 529.20 (10% off)",
    priceMonthly: 49,
    priceYearly: 529.2,
    priceTwoYear: 882,
    currency: "AED",
    maxUsers: 1,
    maxDevices: 3,
    trialDays: 0,
    isTrial: false,
    featuresJson: JSON.stringify(PLAN_FEATURES.pro),
  },
  {
    code: "business" as const,
    name: "Business",
    description: "AED 99/mo · multi-user teams · yearly AED 990 · 2 years AED 1485",
    priceMonthly: 99,
    priceYearly: 990,
    priceTwoYear: 1485,
    currency: "AED",
    maxUsers: 25,
    maxDevices: 50,
    trialDays: 0,
    isTrial: false,
    featuresJson: JSON.stringify(PLAN_FEATURES.business),
  },
];

export function paidPlanCodes(): PlanCode[] {
  return ["starter", "pro", "business"];
}
