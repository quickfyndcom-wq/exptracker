import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_charts.dart';
import '../../../../core/widgets/fin_widgets.dart';

final transactionsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(transactionRepositoryProvider).watchRecent(limit: 200);
});

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transactionsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    final categoriesAsync = ref.watch(transactionRepositoryProvider);

    return FinScaffold(
      title: 'Search',
      subtitle: 'Find income & expenses',
      actions: [
        IconButton(
          tooltip: hide ? 'Show' : 'Hide',
          onPressed: () =>
              ref.read(privacyHideBalancesProvider.notifier).toggle(),
          icon: Icon(hide ? Icons.visibility_off : Icons.visibility),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, color: AppColors.purple),
                hintText: 'Search merchant, notes, tags',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorState(message: e.toString()),
              data: (rows) {
                final q = _search.text.trim().toLowerCase();
                final filtered = q.isEmpty
                    ? rows
                    : rows
                        .where(
                          (t) =>
                              (t.merchant ?? '').toLowerCase().contains(q) ||
                              (t.description ?? '')
                                  .toLowerCase()
                                  .contains(q) ||
                              t.tagsJson.toLowerCase().contains(q),
                        )
                        .toList();
                if (filtered.isEmpty) {
                  return EmptyState(
                    title: 'No transactions found',
                    message: 'Add real income or expenses to see them here.',
                    actionLabel: 'Add transaction',
                    onAction: () => context.push(AppRoutes.addTransaction),
                    color: AppColors.purple,
                  );
                }

                final expensesOnly = filtered
                    .where(
                      (t) =>
                          t.type == 'expense' ||
                          t.type == 'creditCardPurchase' ||
                          t.type == 'remittance',
                    )
                    .toList();
                final incomeOnly = filtered
                    .where((t) => t.type == 'income')
                    .toList();
                final mandatory = expensesOnly
                    .where((t) => t.isMandatory == true)
                    .fold<int>(0, (s, t) => s + t.amountMinor);
                final nonMandatory = expensesOnly
                    .where((t) => t.isMandatory != true)
                    .fold<int>(0, (s, t) => s + t.amountMinor);
                final incomeTotal =
                    incomeOnly.fold<int>(0, (s, t) => s + t.amountMinor);
                final expenseTotal =
                    expensesOnly.fold<int>(0, (s, t) => s + t.amountMinor);
                final currency = filtered.first.currency;

                final byCategory = <String, int>{};
                for (final t in expensesOnly) {
                  final key = t.categoryId ?? 'other';
                  byCategory[key] = (byCategory[key] ?? 0) + t.amountMinor;
                }

                return FutureBuilder(
                  future: categoriesAsync.expenseCategories(),
                  builder: (context, catSnap) {
                    final cats = {for (final c in catSnap.data ?? []) c.id: c.name};
                    final colors = AppColors.chartPalette;
                    final slices = byCategory.entries.toList()
                      ..sort((a, b) => b.value.compareTo(a.value));

                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        ShellInsets.clearance +
                            24 +
                            MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(
                                label: 'Income',
                                value: Money.fromMinor(incomeTotal, currency)
                                    .format(hide: hide, compact: true),
                                icon: Icons.south_west_rounded,
                                color: AppColors.purple,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatTile(
                                label: 'Expenses',
                                value: Money.fromMinor(expenseTotal, currency)
                                    .format(hide: hide, compact: true),
                                icon: Icons.north_east_rounded,
                                color: AppColors.coral,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(
                                label: 'Mandatory',
                                value: Money.fromMinor(mandatory, currency)
                                    .format(hide: hide, compact: true),
                                icon: Icons.priority_high_rounded,
                                color: AppColors.orange,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatTile(
                                label: 'Optional',
                                value: Money.fromMinor(nonMandatory, currency)
                                    .format(hide: hide, compact: true),
                                icon: Icons.shopping_bag_outlined,
                                color: AppColors.pink,
                              ),
                            ),
                          ],
                        ),
                        if (slices.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          FinDonutCard(
                            title: 'Spending by category',
                            currency: currency,
                            hide: hide,
                            slices: [
                              for (var i = 0;
                                  i < slices.length && i < 6;
                                  i++)
                                ChartSlice(
                                  label: cats[slices[i].key] ?? 'Other',
                                  valueMinor: slices[i].value,
                                  color: colors[i % colors.length],
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        const SectionHeader('Transactions', color: AppColors.purple),
                        const SizedBox(height: 8),
                        for (final t in filtered) ...[
                          FinCard(
                            accentColor: t.type == 'income'
                                ? AppColors.purple
                                : AppColors.coral,
                            onTap: () async {
                              final ok = await confirmDelete(
                                context,
                                title: 'Delete transaction?',
                              );
                              if (ok) {
                                await ref
                                    .read(transactionRepositoryProvider)
                                    .softDelete(t.id);
                              }
                            },
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: (t.type == 'income'
                                            ? AppColors.purple
                                            : AppColors.coral)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(
                                    t.type == 'income'
                                        ? Icons.south_west_rounded
                                        : Icons.north_east_rounded,
                                    color: t.type == 'income'
                                        ? AppColors.purple
                                        : AppColors.coral,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.merchant ??
                                            t.description ??
                                            t.type,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        '${t.type}'
                                        '${t.isMandatory == null ? '' : (t.isMandatory! ? ' · Mandatory' : ' · Optional')}'
                                        ' · ${DateFormat.yMMMd().format(t.occurredAt.toLocal())}',
                                        style: const TextStyle(
                                          color: AppColors.slate,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  Money.fromMinor(t.amountMinor, t.currency)
                                      .format(hide: hide),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: t.type == 'income'
                                        ? AppColors.purple
                                        : AppColors.charcoal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
