import 'package:decimal/decimal.dart';
import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

/// Immutable monetary amount stored in integer minor units.
/// Never uses floating-point for ledger math.
class Money implements Comparable<Money> {
  const Money._(this.minorUnits, this.currency);

  /// Creates from minor units (fils, paise, cents).
  factory Money.fromMinor(int minorUnits, String currency) {
    return Money._(minorUnits, currency.toUpperCase());
  }

  /// Creates from a major-unit decimal string, e.g. "1234.56".
  factory Money.fromMajorString(String value, String currency) {
    final decimals = CurrencyCatalog.decimalsFor(currency);
    final normalized = value.trim().replaceAll(',', '');
    if (normalized.isEmpty) {
      return Money.zero(currency);
    }
    final decimal = Decimal.parse(normalized);
    final scale = Decimal.parse('1${'0' * decimals}');
    final minor = (decimal * scale).round().toBigInt().toInt();
    return Money._(minor, currency.toUpperCase());
  }

  /// Creates from a major-unit num. Prefer [fromMajorString] for user input.
  factory Money.fromMajor(num value, String currency) {
    return Money.fromMajorString(value.toString(), currency);
  }

  factory Money.zero(String currency) => Money._(0, currency.toUpperCase());

  final int minorUnits;
  final String currency;

  int get decimals => CurrencyCatalog.decimalsFor(currency);

  Decimal get majorDecimal {
    final scale = Decimal.parse('1${'0' * decimals}');
    return (Decimal.fromInt(minorUnits) / scale).toDecimal(
      scaleOnInfinitePrecision: decimals,
    );
  }

  double get majorAsDouble => majorDecimal.toDouble();

  bool get isZero => minorUnits == 0;
  bool get isPositive => minorUnits > 0;
  bool get isNegative => minorUnits < 0;

  Money abs() => Money._(minorUnits.abs(), currency);
  Money negate() => Money._(-minorUnits, currency);

  Money operator +(Money other) {
    _assertSameCurrency(other);
    return Money._(minorUnits + other.minorUnits, currency);
  }

  Money operator -(Money other) {
    _assertSameCurrency(other);
    return Money._(minorUnits - other.minorUnits, currency);
  }

  Money operator *(int factor) => Money._(minorUnits * factor, currency);

  /// Allocates [amount] proportionally; remainder goes to last part.
  List<Money> allocate(List<int> ratios) {
    if (ratios.isEmpty) return const [];
    final total = ratios.fold<int>(0, (a, b) => a + b);
    if (total == 0) {
      throw ArgumentError('Ratios must sum to a non-zero value');
    }
    final result = <Money>[];
    var allocated = 0;
    for (var i = 0; i < ratios.length; i++) {
      if (i == ratios.length - 1) {
        result.add(Money._(minorUnits - allocated, currency));
      } else {
        final share = (minorUnits * ratios[i]) ~/ total;
        result.add(Money._(share, currency));
        allocated += share;
      }
    }
    return result;
  }

  /// Converts using an explicit rate (units of target per 1 unit of source).
  Money convertTo(String targetCurrency, Decimal rate) {
    if (currency == targetCurrency.toUpperCase()) return this;
    final targetDecimals = CurrencyCatalog.decimalsFor(targetCurrency);
    final sourceScale = Decimal.parse('1${'0' * decimals}');
    final targetScale = Decimal.parse('1${'0' * targetDecimals}');
    final major = (Decimal.fromInt(minorUnits) / sourceScale).toDecimal(
      scaleOnInfinitePrecision: decimals + 8,
    );
    final converted = (major * rate * targetScale).round().toBigInt().toInt();
    return Money._(converted, targetCurrency.toUpperCase());
  }

  String format({bool compact = false, bool hide = false}) {
    if (hide) return '••••••';
    final formatter = NumberFormat.currency(
      name: currency,
      symbol: _symbolFor(currency),
      decimalDigits: decimals,
    );
    if (compact && minorUnits.abs() >= 100000 * (decimals == 0 ? 1 : 100)) {
      return NumberFormat.compactCurrency(
        name: currency,
        symbol: _symbolFor(currency),
        decimalDigits: 1,
      ).format(majorAsDouble);
    }
    return formatter.format(majorAsDouble);
  }

  static String _symbolFor(String code) {
    const symbols = {
      'AED': 'AED ',
      'INR': '₹',
      'USD': '\$',
      'EUR': '€',
      'GBP': '£',
      'SAR': 'SAR ',
      'QAR': 'QAR ',
      'KWD': 'KWD ',
      'BHD': 'BHD ',
      'OMR': 'OMR ',
      'JPY': '¥',
    };
    return symbols[code] ?? '$code ';
  }

  void _assertSameCurrency(Money other) {
    if (currency != other.currency) {
      throw ArgumentError('Currency mismatch: $currency vs ${other.currency}');
    }
  }

  @override
  int compareTo(Money other) {
    _assertSameCurrency(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  @override
  String toString() => format();
}

/// Helpers for interest / EMI calculations using Decimal.
class FinancialMath {
  FinancialMath._();

  /// Reducing-balance EMI.
  /// P * r * (1+r)^n / ((1+r)^n - 1)
  static Money calculateEmi({
    required Money principal,
    required Decimal annualRatePercent,
    required int tenureMonths,
  }) {
    if (tenureMonths <= 0) {
      throw ArgumentError('Tenure must be positive');
    }
    // Zero interest equal split; schedule handles remainder on last payment.
    if (annualRatePercent <= Decimal.zero) {
      final share = (principal.minorUnits + tenureMonths - 1) ~/ tenureMonths;
      return Money.fromMinor(share, principal.currency);
    }

    final monthlyRate = (annualRatePercent / Decimal.fromInt(1200)).toDecimal(
      scaleOnInfinitePrecision: 16,
    );
    final onePlusR = Decimal.one + monthlyRate;
    var power = Decimal.one;
    for (var i = 0; i < tenureMonths; i++) {
      power = power * onePlusR;
    }
    final numerator = principal.majorDecimal * monthlyRate * power;
    final denominator = power - Decimal.one;
    final emiMajor = (numerator / denominator).toDecimal(
      scaleOnInfinitePrecision: 8,
    );
    return Money.fromMajorString(
      emiMajor.toStringAsFixed(principal.decimals),
      principal.currency,
    );
  }

  /// One period of interest on remaining principal (e.g. 10% of 10,000 = 1,000).
  /// Used for informal personal debts where rate is charged on outstanding balance.
  static Money periodInterestOnBalance({
    required Money principal,
    required Decimal ratePercent,
  }) {
    if (principal.minorUnits <= 0 || ratePercent <= Decimal.zero) {
      return Money.zero(principal.currency);
    }
    final interest = principal.majorDecimal *
        (ratePercent / Decimal.fromInt(100)).toDecimal(
          scaleOnInfinitePrecision: 12,
        );
    return Money.fromMajorString(
      interest.toStringAsFixed(principal.decimals),
      principal.currency,
    );
  }

  /// Split a repayment: interest first, then principal (reducing balance).
  static ({Money interest, Money principal, Money leftover}) splitDebtPayment({
    required Money payment,
    required Money accruedInterest,
    required Money outstandingPrincipal,
  }) {
    payment._assertSameCurrency(accruedInterest);
    payment._assertSameCurrency(outstandingPrincipal);
    final toInterest = Money.fromMinor(
      payment.minorUnits < accruedInterest.minorUnits
          ? payment.minorUnits
          : accruedInterest.minorUnits,
      payment.currency,
    );
    final afterInterest = payment.minorUnits - toInterest.minorUnits;
    final toPrincipal = Money.fromMinor(
      afterInterest < outstandingPrincipal.minorUnits
          ? afterInterest
          : outstandingPrincipal.minorUnits,
      payment.currency,
    );
    final leftover = Money.fromMinor(
      payment.minorUnits - toInterest.minorUnits - toPrincipal.minorUnits,
      payment.currency,
    );
    return (interest: toInterest, principal: toPrincipal, leftover: leftover);
  }

  /// Flat-rate total interest = P * annualRate * years.
  static Money flatInterest({
    required Money principal,
    required Decimal annualRatePercent,
    required int tenureMonths,
  }) {
    final years = (Decimal.fromInt(tenureMonths) / Decimal.fromInt(12))
        .toDecimal(scaleOnInfinitePrecision: 8);
    final interest =
        principal.majorDecimal *
        (annualRatePercent / Decimal.fromInt(100)).toDecimal(
          scaleOnInfinitePrecision: 8,
        ) *
        years;
    return Money.fromMajorString(
      interest.toStringAsFixed(principal.decimals),
      principal.currency,
    );
  }

  /// Builds amortization rows for reducing-balance loans.
  static List<AmortizationRow> reducingSchedule({
    required Money principal,
    required Decimal annualRatePercent,
    required int tenureMonths,
    required DateTime startDate,
    int? dueDay,
  }) {
    if (annualRatePercent <= Decimal.zero) {
      return zeroInterestSchedule(
        principal: principal,
        tenureMonths: tenureMonths,
        startDate: startDate,
        dueDay: dueDay,
      );
    }

    final emi = calculateEmi(
      principal: principal,
      annualRatePercent: annualRatePercent,
      tenureMonths: tenureMonths,
    );
    final monthlyRate = (annualRatePercent / Decimal.fromInt(1200)).toDecimal(
      scaleOnInfinitePrecision: 16,
    );

    final rows = <AmortizationRow>[];
    var balance = principal;
    for (var i = 1; i <= tenureMonths; i++) {
      final interestMajor = balance.majorDecimal * monthlyRate;
      final interest = Money.fromMajorString(
        interestMajor.toStringAsFixed(principal.decimals),
        principal.currency,
      );
      var principalPart = emi - interest;
      if (i == tenureMonths || principalPart.minorUnits > balance.minorUnits) {
        principalPart = balance;
      }
      final payment = principalPart + interest;
      balance = balance - principalPart;
      if (balance.minorUnits < 0) balance = Money.zero(principal.currency);

      rows.add(
        AmortizationRow(
          installmentNumber: i,
          dueDate: _due(startDate, i, dueDay: dueDay),
          payment: payment,
          principal: principalPart,
          interest: interest,
          remainingBalance: balance,
        ),
      );
    }
    return rows;
  }

  static List<AmortizationRow> zeroInterestSchedule({
    required Money principal,
    required int tenureMonths,
    required DateTime startDate,
    int? dueDay,
  }) {
    final base = principal.minorUnits ~/ tenureMonths;
    var remainder = principal.minorUnits % tenureMonths;
    final rows = <AmortizationRow>[];
    var balance = principal.minorUnits;
    for (var i = 1; i <= tenureMonths; i++) {
      final extra = remainder > 0 ? 1 : 0;
      if (remainder > 0) remainder--;
      final principalPart = base + extra;
      balance -= principalPart;
      final money = Money.fromMinor(principalPart, principal.currency);
      rows.add(
        AmortizationRow(
          installmentNumber: i,
          dueDate: _due(startDate, i, dueDay: dueDay),
          payment: money,
          principal: money,
          interest: Money.zero(principal.currency),
          remainingBalance: Money.fromMinor(balance, principal.currency),
        ),
      );
    }
    return rows;
  }

  static List<AmortizationRow> flatSchedule({
    required Money principal,
    required Decimal annualRatePercent,
    required int tenureMonths,
    required DateTime startDate,
    int? dueDay,
  }) {
    final interest = flatInterest(
      principal: principal,
      annualRatePercent: annualRatePercent,
      tenureMonths: tenureMonths,
    );
    final total = principal + interest;
    final paymentBase = total.minorUnits ~/ tenureMonths;
    var rem = total.minorUnits % tenureMonths;
    final principalBase = principal.minorUnits ~/ tenureMonths;
    var pRem = principal.minorUnits % tenureMonths;

    final rows = <AmortizationRow>[];
    var balance = principal.minorUnits;
    for (var i = 1; i <= tenureMonths; i++) {
      final payExtra = rem > 0 ? 1 : 0;
      if (rem > 0) rem--;
      final pExtra = pRem > 0 ? 1 : 0;
      if (pRem > 0) pRem--;
      final paymentMinor = paymentBase + payExtra;
      final principalMinor = principalBase + pExtra;
      final interestMinor = paymentMinor - principalMinor;
      balance -= principalMinor;
      rows.add(
        AmortizationRow(
          installmentNumber: i,
          dueDate: _due(startDate, i, dueDay: dueDay),
          payment: Money.fromMinor(paymentMinor, principal.currency),
          principal: Money.fromMinor(principalMinor, principal.currency),
          interest: Money.fromMinor(interestMinor, principal.currency),
          remainingBalance: Money.fromMinor(
            balance < 0 ? 0 : balance,
            principal.currency,
          ),
        ),
      );
    }
    return rows;
  }

  /// Installment 1 falls on [startDate]'s month using [dueDay] (or start day).
  static DateTime _due(DateTime startDate, int installmentNumber, {int? dueDay}) {
    final dayOfMonth = dueDay ?? startDate.day;
    final target = DateTime(
      startDate.year,
      startDate.month + (installmentNumber - 1),
      1,
    );
    final lastDay = DateTime(target.year, target.month + 1, 0).day;
    final day = dayOfMonth.clamp(1, lastDay);
    return DateTime(target.year, target.month, day);
  }
}

class AmortizationRow {
  const AmortizationRow({
    required this.installmentNumber,
    required this.dueDate,
    required this.payment,
    required this.principal,
    required this.interest,
    required this.remainingBalance,
  });

  final int installmentNumber;
  final DateTime dueDate;
  final Money payment;
  final Money principal;
  final Money interest;
  final Money remainingBalance;
}
