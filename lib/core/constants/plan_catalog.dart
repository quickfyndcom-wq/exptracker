/// Mirrors SaaS `src/lib/plans.ts` — Free limited · 7-day full trial · 3 paid.
class PlanCatalog {
  PlanCatalog._();

  static const int trialDays = 7;

  static const List<FinPlanInfo> all = [
    FinPlanInfo(
      code: 'free',
      name: 'Free',
      blurb: 'Forever · limited access',
      priceLabel: 'AED 0',
      highlights: [
        'Up to 3 wallets',
        'Expenses, income, cash',
        '1 budget · 1 savings goal',
        'No AI / remittance / debt hub',
      ],
      isFree: true,
    ),
    FinPlanInfo(
      code: 'trial',
      name: 'Trial',
      blurb: '$trialDays days · full access',
      priceLabel: 'AED 0',
      highlights: [
        'All modules unlocked',
        'AI · splits · remittances',
        'Web + mobile license',
        'No card required',
      ],
      isTrial: true,
    ),
    FinPlanInfo(
      code: 'starter',
      name: 'Starter',
      blurb: 'Personal finance',
      priceLabel: 'AED 29 / mo',
      highlights: [
        'Unlimited wallets',
        'Loans, cards, bills',
        'Reports & cloud sync',
        'Up to 2 devices',
      ],
      isPaid: true,
    ),
    FinPlanInfo(
      code: 'pro',
      name: 'Pro',
      blurb: 'AI + remittances + splits',
      priceLabel: 'AED 49 / mo',
      highlights: [
        'Everything in Starter',
        'AI autofill & FX tips',
        'Family remittances & splits',
        'Debt hub · planner',
      ],
      isPaid: true,
      popular: true,
    ),
    FinPlanInfo(
      code: 'business',
      name: 'Business',
      blurb: 'Teams · up to 25 seats',
      priceLabel: 'AED 99 / mo',
      highlights: [
        'Everything in Pro',
        'Multi-user org access',
        'Up to 50 devices',
        'Priority support',
      ],
      isPaid: true,
    ),
  ];
}

class FinPlanInfo {
  const FinPlanInfo({
    required this.code,
    required this.name,
    required this.blurb,
    required this.priceLabel,
    required this.highlights,
    this.isFree = false,
    this.isTrial = false,
    this.isPaid = false,
    this.popular = false,
  });

  final String code;
  final String name;
  final String blurb;
  final String priceLabel;
  final List<String> highlights;
  final bool isFree;
  final bool isTrial;
  final bool isPaid;
  final bool popular;
}
