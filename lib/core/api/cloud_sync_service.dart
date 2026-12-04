import 'package:drift/drift.dart';

import '../constants/enums.dart';
import '../database/app_database.dart';
import '../services/notification_service.dart';
import '../utils/id_generator.dart';
import 'fintrack_api_client.dart';

/// Pulls cloud wallets/transactions into the local Drift database.
class CloudSyncService {
  CloudSyncService(this._db, this._api, {NotificationService? notifications})
      : _notifications = notifications ?? NotificationService();

  final AppDatabase _db;
  final FintrackApiClient _api;
  final NotificationService _notifications;

  Future<
      ({
        int wallets,
        int transactions,
        int budgets,
        int savings,
        int income,
        int alerts,
      })> pull() async {
    final remoteWallets = await _api.wallets();
    final remoteTx = await _api.transactions();
    final remoteBudgets = await _api.budgets();
    final remoteSavings = await _api.savingsGoals();
    final remoteIncome = await _api.incomeSources();

    var walletCount = 0;
    for (final raw in remoteWallets) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] as String?) ?? IdGenerator.newId();
      final name = (map['name'] as String?) ?? 'Wallet';
      final type = _mapType(map['type'] as String?);
      final currency = (map['currency'] as String?) ?? 'AED';
      final balanceMinor = (map['balanceMinor'] as num?)?.toInt() ?? 0;
      final now = DateTime.now().toUtc();

      final existing = await (_db.select(_db.accounts)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();

      if (existing == null) {
        await _db.into(_db.accounts).insert(
              AccountsCompanion.insert(
                id: id,
                name: name,
                type: type.name,
                bankName: Value(map['bankName'] as String?),
                nickname: Value(map['nickname'] as String?),
                lastFour: Value(map['lastFour'] as String?),
                countryCode: Value((map['countryCode'] as String?) ?? 'AE'),
                currency: currency,
                openingBalanceMinor: balanceMinor,
                openingBalanceDate: now,
                currentBalanceMinor: balanceMinor,
                colorValue: Value(_colorInt(map['colorHex'] as String?)),
                notes: Value(map['notes'] as String?),
                isActive: const Value(true),
                includeInNetWorth:
                    Value((map['includeInTotal'] as bool?) ?? true),
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        await (_db.update(_db.accounts)..where((t) => t.id.equals(id))).write(
          AccountsCompanion(
            name: Value(name),
            bankName: Value(map['bankName'] as String?),
            nickname: Value(map['nickname'] as String?),
            lastFour: Value(map['lastFour'] as String?),
            currentBalanceMinor: Value(balanceMinor),
            updatedAt: Value(now),
          ),
        );
      }
      walletCount++;
    }

    var txCount = 0;
    for (final raw in remoteTx) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] as String?) ?? IdGenerator.newId();
      final existing = await (_db.select(_db.transactions)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (existing != null) continue;

      final type = (map['type'] as String?) == 'income'
          ? TransactionType.income
          : TransactionType.expense;
      final amountMinor = (map['amountMinor'] as num?)?.toInt() ?? 0;
      final currency = (map['currency'] as String?) ?? 'AED';
      final occurredAt = DateTime.tryParse(map['occurredAt']?.toString() ?? '')
              ?.toUtc() ??
          DateTime.now().toUtc();
      final now = DateTime.now().toUtc();

      await _db.into(_db.transactions).insert(
            TransactionsCompanion.insert(
              id: id,
              operationId: 'cloud-$id',
              type: type.name,
              status: TransactionStatus.posted.name,
              amountMinor: amountMinor,
              currency: currency,
              occurredAt: occurredAt,
              accountId: Value(map['walletId'] as String?),
              merchant: Value(map['merchant'] as String?),
              description: Value(map['description'] as String?),
              paymentMethod: Value(map['paymentMethod'] as String?),
              createdAt: now,
              updatedAt: now,
            ),
          );
      txCount++;
    }

    var budgetCount = 0;
    for (final raw in remoteBudgets) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] as String?) ?? IdGenerator.newId();
      final existing = await (_db.select(_db.budgets)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (existing != null) continue;
      final now = DateTime.now().toUtc();
      final start = DateTime.tryParse(map['startDate']?.toString() ?? '')?.toUtc() ??
          now;
      await _db.into(_db.budgets).insert(
            BudgetsCompanion.insert(
              id: id,
              name: (map['name'] as String?) ?? 'Budget',
              period: (map['period'] as String?) ?? 'monthly',
              categoryId: Value(map['categoryId'] as String?),
              amountMinor: (map['limitMinor'] as num?)?.toInt() ?? 0,
              currency: (map['currency'] as String?) ?? 'AED',
              startDate: start,
              createdAt: now,
              updatedAt: now,
            ),
          );
      budgetCount++;
    }

    var savingsCount = 0;
    for (final raw in remoteSavings) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] as String?) ?? IdGenerator.newId();
      final existing = await (_db.select(_db.savingsGoals)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (existing != null) {
        await (_db.update(_db.savingsGoals)..where((t) => t.id.equals(id)))
            .write(
          SavingsGoalsCompanion(
            currentAmountMinor:
                Value((map['savedMinor'] as num?)?.toInt() ?? 0),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
        savingsCount++;
        continue;
      }
      final now = DateTime.now().toUtc();
      await _db.into(_db.savingsGoals).insert(
            SavingsGoalsCompanion.insert(
              id: id,
              name: (map['name'] as String?) ?? 'Goal',
              targetAmountMinor: (map['targetMinor'] as num?)?.toInt() ?? 0,
              currentAmountMinor:
                  Value((map['savedMinor'] as num?)?.toInt() ?? 0),
              currency: (map['currency'] as String?) ?? 'AED',
              linkedAccountId: Value(map['walletId'] as String?),
              createdAt: now,
              updatedAt: now,
            ),
          );
      savingsCount++;
    }

    var incomeCount = 0;
    for (final raw in remoteIncome) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = (map['id'] as String?) ?? IdGenerator.newId();
      final existing = await (_db.select(_db.incomeSources)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (existing != null) continue;
      final now = DateTime.now().toUtc();
      await _db.into(_db.incomeSources).insert(
            IncomeSourcesCompanion.insert(
              id: id,
              name: (map['name'] as String?) ?? 'Income',
              category: (map['kind'] as String?) ?? 'salary',
              frequency: 'monthly',
              amountMinor: (map['amountMinor'] as num?)?.toInt() ?? 0,
              currency: (map['currency'] as String?) ?? 'AED',
              description: Value(map['notes'] as String?),
              createdAt: now,
              updatedAt: now,
            ),
          );
      incomeCount++;
    }

    var alertCount = 0;
    try {
      alertCount = await _notifications.syncDueAlertsFromCloud();
    } catch (_) {
      // Sync still succeeds if local notifications fail.
    }

    return (
      wallets: walletCount,
      transactions: txCount,
      budgets: budgetCount,
      savings: savingsCount,
      income: incomeCount,
      alerts: alertCount,
    );
  }

  AccountType _mapType(String? type) {
    switch (type) {
      case 'savings':
        return AccountType.savings;
      case 'salary':
        return AccountType.salary;
      case 'cash':
        return AccountType.cash;
      case 'creditCard':
        return AccountType.creditCard;
      case 'fixedDeposit':
        return AccountType.fixedDeposit;
      case 'digitalWallet':
        return AccountType.digitalWallet;
      default:
        return AccountType.current;
    }
  }

  int _colorInt(String? hex) {
    if (hex == null || hex.isEmpty) return 0xFF0F9F86;
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return 0xFF0F9F86;
    return cleaned.length == 6 ? (0xFF000000 | value) : value;
  }
}
