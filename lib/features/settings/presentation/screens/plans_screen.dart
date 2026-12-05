import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/plan_catalog.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fin_widgets.dart';

/// Same packaging as the website: Free · 7-day trial · Starter · Pro · Business.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});

  static const _billingUrl = 'https://www.fintrack.site/app/billing';

  Future<void> _openBilling(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: _billingUrl));
    await Share.share(
      'Manage FinTrack billing: $_billingUrl',
      subject: 'FinTrack plans',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Billing link copied — open in browser')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FinScaffold(
      title: 'Plans',
      subtitle: 'Free limited · ${PlanCatalog.trialDays}-day full trial · 3 paid',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'How it works',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'New accounts get ${PlanCatalog.trialDays} days of full features. '
                  'After that you stay on Free (limited) or subscribe to Starter, Pro, or Business on the website.',
                  style: const TextStyle(
                    color: AppColors.slate,
                    height: 1.4,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _openBilling(context),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Manage billing on web'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final plan in PlanCatalog.all) ...[
            _PlanTile(
              plan: plan,
              onUpgrade:
                  plan.isPaid ? () => _openBilling(context) : null,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, this.onUpgrade});

  final FinPlanInfo plan;
  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context) {
    return FinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      plan.blurb,
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (plan.popular)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.purple.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Popular',
                    style: TextStyle(
                      color: AppColors.purple,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            plan.priceLabel,
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 20,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(height: 10),
          for (final h in plan.highlights)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_rounded, size: 16, color: AppColors.teal),
                  const SizedBox(width: 8),
                  Expanded(child: Text(h, style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
          if (onUpgrade != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onUpgrade,
              child: Text('Upgrade to ${plan.name}'),
            ),
          ],
        ],
      ),
    );
  }
}
