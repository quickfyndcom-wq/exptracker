import 'package:decimal/decimal.dart';
import 'package:fintrack/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('stores AED in fils without floating point drift', () {
      final a = Money.fromMajorString('10.25', 'AED');
      final b = Money.fromMajorString('0.05', 'AED');
      expect((a + b).minorUnits, 1030);
      expect((a + b).format(hide: false), contains('10.30'));
    });

    test('rejects currency mismatch', () {
      expect(
        () => Money.fromMinor(100, 'AED') + Money.fromMinor(100, 'INR'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('converts with explicit rate and preserves historical precision', () {
      final aed = Money.fromMajorString('100', 'AED');
      final inr = aed.convertTo('INR', Decimal.parse('22.5'));
      expect(inr.minorUnits, 225000);
      expect(inr.currency, 'INR');
    });
  });

  group('EMI / amortization', () {
    test('zero-interest equal split with remainder', () {
      final principal = Money.fromMajorString('1000', 'AED');
      final rows = FinancialMath.zeroInterestSchedule(
        principal: principal,
        tenureMonths: 3,
        startDate: DateTime(2024, 1, 31),
      );
      expect(rows.length, 3);
      final total = rows.fold<int>(0, (s, r) => s + r.principal.minorUnits);
      expect(total, principal.minorUnits);
      // Month-end clamping across Jan 31 → Feb
      expect(rows.first.dueDate.month, 2);
      expect(rows.first.dueDate.day, lessThanOrEqualTo(29));
    });

    test('reducing-balance EMI positive with interest', () {
      final principal = Money.fromMajorString('10000', 'AED');
      final emi = FinancialMath.calculateEmi(
        principal: principal,
        annualRatePercent: Decimal.parse('6'),
        tenureMonths: 12,
      );
      expect(emi.isPositive, isTrue);
      final schedule = FinancialMath.reducingSchedule(
        principal: principal,
        annualRatePercent: Decimal.parse('6'),
        tenureMonths: 12,
        startDate: DateTime(2024, 1, 1),
      );
      expect(schedule.length, 12);
      expect(schedule.last.remainingBalance.isZero, isTrue);
      final interestTotal = schedule.fold<int>(
        0,
        (s, r) => s + r.interest.minorUnits,
      );
      expect(interestTotal, greaterThan(0));
    });

    test('leap year February handling', () {
      final date = DateTime(2024, 1, 31);
      final next = DateTime(date.year, date.month + 1, date.day);
      // Dart overflows to March 2 for non-leap clamp; schedule uses clamp helper.
      final rows = FinancialMath.zeroInterestSchedule(
        principal: Money.fromMinor(200, 'AED'),
        tenureMonths: 2,
        startDate: DateTime(2024, 1, 31),
      );
      expect(rows.first.dueDate, DateTime(2024, 2, 29));
      expect(next.isAfter(DateTime(2024, 2, 1)), isTrue);
    });
  });
}
