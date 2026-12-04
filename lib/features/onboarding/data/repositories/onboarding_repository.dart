import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/security/security_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';
import '../../../accounts/data/repositories/account_repository.dart';

class OnboardingData {
  OnboardingData({
    required this.name,
    required this.countryCode,
    required this.primaryCurrency,
    required this.secondaryCurrency,
    this.monthlySalary,
    this.salaryDay,
    this.cashBalance,
    this.bankAccounts = const [],
    this.existingLoans = const [],
    this.creditCards = const [],
    this.monthlyFamilySupport,
    this.monthlySavingsTarget,
    this.pin,
    this.enableBiometric = false,
  });

  final String name;
  final String countryCode;
  final String primaryCurrency;
  final String secondaryCurrency;
  final Money? monthlySalary;
  final int? salaryDay;
  final Money? cashBalance;
  final List<SeedAccount> bankAccounts;
  final List<SeedLoan> existingLoans;
  final List<SeedCard> creditCards;
  final Money? monthlyFamilySupport;
  final Money? monthlySavingsTarget;
  final String? pin;
  final bool enableBiometric;
}

class SeedAccount {
  SeedAccount({
    required this.name,
    required this.type,
    required this.balance,
    this.bankName,
    this.lastFour,
  });
  final String name;
  final AccountType type;
  final Money balance;
  final String? bankName;
  final String? lastFour;
}

class SeedLoan {
  SeedLoan({
    required this.name,
    required this.lender,
    required this.outstanding,
  });
  final String name;
  final String lender;
  final Money outstanding;
}

class SeedCard {
  SeedCard({
    required this.nickname,
    required this.bankName,
    required this.outstanding,
    this.lastFour,
    this.limit,
  });
  final String nickname;
  final String bankName;
  final Money outstanding;
  final String? lastFour;
  final Money? limit;
}

class OnboardingRepository {
  OnboardingRepository(this._db, this._accounts, this._security);
  final AppDatabase _db;
  final AccountRepository _accounts;
  final SecurityService _security;

  Future<bool> isComplete() async {
    final profile = await (_db.select(
      _db.userProfiles,
    )..where((t) => t.onboardingCompleted.equals(true))).getSingleOrNull();
    return profile != null;
  }

  Future<UserProfile?> currentProfile() {
    return (_db.select(_db.userProfiles)
          ..where((t) => t.archivedAt.isNull())
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> complete(OnboardingData data) async {
    final now = DateTime.now().toUtc();
    final profileId = IdGenerator.newId();
    await _db
        .into(_db.userProfiles)
        .insert(
          UserProfilesCompanion.insert(
            id: profileId,
            name: data.name.trim(),
            countryCode: data.countryCode,
            primaryCurrency: data.primaryCurrency,
            secondaryCurrency: data.secondaryCurrency,
            monthlySalaryMinor: Value(data.monthlySalary?.minorUnits ?? 0),
            salaryDay: Value(data.salaryDay),
            monthlyFamilySupportMinor: Value(
              data.monthlyFamilySupport?.minorUnits ?? 0,
            ),
            monthlySavingsTargetMinor: Value(
              data.monthlySavingsTarget?.minorUnits ?? 0,
            ),
            onboardingCompleted: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'primary_currency',
            value: data.primaryCurrency,
            updatedAt: now,
          ),
        );
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'secondary_currency',
            value: data.secondaryCurrency,
            updatedAt: now,
          ),
        );

    if (data.cashBalance != null) {
      await _accounts.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currency: data.primaryCurrency,
        openingBalance: data.cashBalance!,
        openingBalanceDate: now,
        iconName: 'payments',
      );
    }

    for (final a in data.bankAccounts) {
      await _accounts.createAccount(
        name: a.name,
        type: a.type,
        currency: a.balance.currency,
        openingBalance: a.balance,
        openingBalanceDate: now,
        bankName: a.bankName,
        lastFour: a.lastFour,
      );
    }

    for (final c in data.creditCards) {
      final accountId = await _accounts.createAccount(
        name: c.nickname,
        type: AccountType.creditCard,
        currency: c.outstanding.currency,
        openingBalance: c.outstanding,
        openingBalanceDate: now,
        bankName: c.bankName,
        lastFour: c.lastFour,
        iconName: 'credit_card',
      );
      final card = await (_db.select(
        _db.creditCards,
      )..where((t) => t.accountId.equals(accountId))).getSingleOrNull();
      if (card != null && c.limit != null) {
        await (_db.update(
          _db.creditCards,
        )..where((t) => t.id.equals(card.id))).write(
          CreditCardsCompanion(
            creditLimitMinor: Value(c.limit!.minorUnits),
            updatedAt: Value(now),
          ),
        );
      }
    }

    // Existing loans as liabilities without disbursement.
    for (final loan in data.existingLoans) {
      final liabilityId = IdGenerator.newId();
      await _db
          .into(_db.accounts)
          .insert(
            AccountsCompanion.insert(
              id: liabilityId,
              name: '${loan.name} (liability)',
              type: AccountType.other.name,
              currency: loan.outstanding.currency,
              openingBalanceMinor: loan.outstanding.minorUnits,
              openingBalanceDate: now,
              currentBalanceMinor: loan.outstanding.minorUnits,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db
          .into(_db.loans)
          .insert(
            LoansCompanion.insert(
              id: IdGenerator.newId(),
              name: loan.name,
              lender: loan.lender,
              loanType: LoanType.other.name,
              originalPrincipalMinor: loan.outstanding.minorUnits,
              outstandingPrincipalMinor: loan.outstanding.minorUnits,
              currency: loan.outstanding.currency,
              interestRate: '0',
              interestMethod: InterestMethod.zeroInterest.name,
              startDate: now,
              durationMonths: 1,
              monthlyEmiMinor: loan.outstanding.minorUnits,
              paymentDueDay: now.day,
              installmentCount: 1,
              status: LoanStatus.active.name,
              liabilityAccountId: liabilityId,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    if (data.pin != null && data.pin!.isNotEmpty) {
      await _security.setPin(data.pin!);
      await _security.setBiometricEnabled(data.enableBiometric);
      await _security.setLocked(false);
    }
  }
}
