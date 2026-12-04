#!/usr/bin/env python3
"""Generate FinTrack Phase 1–8 foundation source files."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LIB = ROOT / "lib"


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print(f"wrote {rel}")


# --- Theme ---
w(
    "lib/core/theme/app_theme.dart",
    r'''
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.indigo,
      brightness: Brightness.light,
      primary: AppColors.indigo,
      secondary: AppColors.emerald,
      error: AppColors.coral,
      surface: AppColors.mist,
    );
    return _build(base, Brightness.light);
  }

  static ThemeData dark() {
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.indigoSoft,
      brightness: Brightness.dark,
      primary: AppColors.indigoSoft,
      secondary: AppColors.emeraldSoft,
      error: AppColors.coral,
      surface: AppColors.surfaceDark,
    );
    return _build(base, Brightness.dark);
  }

  static ThemeData _build(ColorScheme scheme, Brightness brightness) {
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(
      brightness == Brightness.dark
          ? ThemeData.dark().textTheme
          : ThemeData.light().textTheme,
    );
    final display = GoogleFonts.manropeTextTheme(textTheme);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme.merge(display),
      scaffoldBackgroundColor:
          brightness == Brightness.dark ? AppColors.navy : AppColors.mist,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: brightness == Brightness.dark
            ? AppColors.cardDark
            : AppColors.cardLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: scheme.primary.withValues(alpha: 0.15),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.emerald,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark
            ? AppColors.navyLight
            : Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.5),
        space: 1,
      ),
    );
  }
}
''',
)

w(
    "lib/core/theme/theme_mode_provider.dart",
    r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>((ref) {
  return ThemeModeController();
});

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(ThemeMode.system) {
    _load();
  }

  static const _key = 'fintrack_theme_mode';
  final _storage = const FlutterSecureStorage();

  Future<void> _load() async {
    final value = await _storage.read(key: _key);
    state = switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _storage.write(key: _key, value: value);
  }
}
''',
)

w(
    "lib/core/errors/failures.dart",
    r'''
import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message);
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class InsufficientBalanceFailure extends Failure {
  const InsufficientBalanceFailure(super.message);
}

class DuplicateOperationFailure extends Failure {
  const DuplicateOperationFailure(super.message);
}

class BackupFailure extends Failure {
  const BackupFailure(super.message);
}

class ConflictFailure extends Failure {
  const ConflictFailure(super.message);
}
''',
)

w(
    "lib/core/utils/id_generator.dart",
    r'''
import 'package:uuid/uuid.dart';

class IdGenerator {
  IdGenerator._();
  static const _uuid = Uuid();

  static String newId() => _uuid.v4();

  /// Deterministic operation id to prevent duplicates.
  static String operationId(String prefix, String seed) =>
      '$prefix:${seed.hashCode.toRadixString(16)}';
}
''',
)

w(
    "lib/core/utils/date_utils.dart",
    r'''
/// Calendar helpers that correctly handle month-end and leap years.
class FinDateUtils {
  FinDateUtils._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);

  static DateTime endOfMonth(DateTime d) =>
      DateTime(d.year, d.month + 1, 0, 23, 59, 59, 999);

  static DateTime startOfWeek(DateTime d) {
    final weekday = d.weekday; // Mon=1
    return dateOnly(d).subtract(Duration(days: weekday - 1));
  }

  static DateTime endOfWeek(DateTime d) {
    final start = startOfWeek(d);
    return DateTime(start.year, start.month, start.day + 6, 23, 59, 59, 999);
  }

  static DateTime startOfYear(DateTime d) => DateTime(d.year, 1, 1);

  static DateTime endOfYear(DateTime d) =>
      DateTime(d.year, 12, 31, 23, 59, 59, 999);

  /// Adds [months] while clamping to the last valid day of the target month.
  static DateTime addMonthsClamped(DateTime date, int months) {
    final target = DateTime(date.year, date.month + months, 1);
    final lastDay = DateTime(target.year, target.month + 1, 0).day;
    final day = date.day > lastDay ? lastDay : date.day;
    return DateTime(
      target.year,
      target.month,
      day,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
    );
  }

  /// Occurrence unique key for recurring rules.
  static String occurrenceKey(String ruleId, DateTime due) =>
      '$ruleId:${due.year.toString().padLeft(4, '0')}-'
      '${due.month.toString().padLeft(2, '0')}-'
      '${due.day.toString().padLeft(2, '0')}';

  static int daysLeftInMonth(DateTime from) {
    final end = endOfMonth(from);
    return end.difference(dateOnly(from)).inDays + 1;
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
''',
)

w(
    "lib/core/constants/enums.dart",
    r'''
enum AccountType {
  savings,
  current,
  salary,
  cash,
  digitalWallet,
  creditCard,
  investment,
  other,
}

enum TransactionType {
  income,
  expense,
  transfer,
  adjustment,
  loanDisbursement,
  loanPayment,
  creditCardPurchase,
  creditCardPayment,
  remittance,
  debtLent,
  debtBorrowed,
  debtRepayment,
  savingsContribution,
}

enum TransactionStatus { pending, posted, reversed, cancelled }

enum LedgerAccountKind { asset, liability, equity, income, expense }

enum IncomeType {
  salary,
  bonus,
  overtime,
  freelance,
  business,
  commission,
  rental,
  refund,
  other,
}

enum LoanType {
  personal,
  car,
  bank,
  education,
  home,
  creditCardInstallment,
  bnpl,
  friends,
  family,
  other,
}

enum InterestMethod { reducingBalance, flatRate, zeroInterest, manual }

enum LoanStatus { active, paidOff, overdue, settled, cancelled }

enum DebtDirection { borrowed, lent }

enum RecurringFrequency { daily, weekly, monthly, quarterly, yearly }

enum PaymentOccurrenceStatus {
  upcoming,
  dueToday,
  overdue,
  partiallyPaid,
  paid,
  skipped,
  cancelled,
}

enum BudgetPeriod { daily, weekly, monthly, custom }

enum RemittanceStatus { planned, pending, completed, cancelled }

enum ThemePreference { system, light, dark }

enum InsightSeverity { info, warning, critical, positive }

extension AccountTypeX on AccountType {
  String get label => switch (this) {
        AccountType.savings => 'Savings account',
        AccountType.current => 'Current account',
        AccountType.salary => 'Salary account',
        AccountType.cash => 'Cash wallet',
        AccountType.digitalWallet => 'Digital wallet',
        AccountType.creditCard => 'Credit card',
        AccountType.investment => 'Investment account',
        AccountType.other => 'Other financial account',
      };

  bool get isLiability => this == AccountType.creditCard;
  bool get isLiquid =>
      this == AccountType.savings ||
      this == AccountType.current ||
      this == AccountType.salary ||
      this == AccountType.cash ||
      this == AccountType.digitalWallet;
}
''',
)

print("phase1 core utils done")
