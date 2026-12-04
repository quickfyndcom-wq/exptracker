import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../utils/id_generator.dart';
import '../utils/money.dart';

class FxQuote {
  const FxQuote({
    required this.baseCurrency,
    required this.quoteCurrency,
    required this.rate,
    required this.asOf,
    required this.source,
  });

  final String baseCurrency;
  final String quoteCurrency;
  final Decimal rate;
  final DateTime asOf;
  final String source;
}

/// Lookup and convert using stored exchange rates (decimal-safe).
class FxService {
  FxService(this._db);

  final AppDatabase _db;

  Future<FxQuote?> findRate(String from, String to) async {
    final base = from.toUpperCase();
    final quote = to.toUpperCase();
    if (base == quote) {
      return FxQuote(
        baseCurrency: base,
        quoteCurrency: quote,
        rate: Decimal.one,
        asOf: DateTime.now().toUtc(),
        source: 'identity',
      );
    }

    final direct =
        await (_db.select(_db.exchangeRates)
              ..where((t) => t.baseCurrency.equals(base))
              ..where((t) => t.quoteCurrency.equals(quote))
              ..orderBy([(t) => OrderingTerm.desc(t.asOf)])
              ..limit(1))
            .getSingleOrNull();
    if (direct != null) {
      return FxQuote(
        baseCurrency: base,
        quoteCurrency: quote,
        rate: Decimal.parse(direct.rate),
        asOf: direct.asOf,
        source: direct.source,
      );
    }

    final inverse =
        await (_db.select(_db.exchangeRates)
              ..where((t) => t.baseCurrency.equals(quote))
              ..where((t) => t.quoteCurrency.equals(base))
              ..orderBy([(t) => OrderingTerm.desc(t.asOf)])
              ..limit(1))
            .getSingleOrNull();
    if (inverse != null) {
      final inv = Decimal.parse(inverse.rate);
      if (inv == Decimal.zero) return null;
      final rate = (Decimal.one / inv).toDecimal(scaleOnInfinitePrecision: 12);
      return FxQuote(
        baseCurrency: base,
        quoteCurrency: quote,
        rate: rate,
        asOf: inverse.asOf,
        source: '${inverse.source}:inverse',
      );
    }

    // Bridge via AED when possible.
    final toAed = await findRate(base, 'AED');
    final fromAed = await findRate('AED', quote);
    if (toAed != null && fromAed != null && base != 'AED' && quote != 'AED') {
      final bridged = toAed.rate * fromAed.rate;
      return FxQuote(
        baseCurrency: base,
        quoteCurrency: quote,
        rate: bridged,
        asOf: toAed.asOf.isAfter(fromAed.asOf) ? toAed.asOf : fromAed.asOf,
        source: 'bridge:AED',
      );
    }
    return null;
  }

  Future<Money> convert(Money amount, String targetCurrency) async {
    final target = targetCurrency.toUpperCase();
    if (amount.currency == target) return amount;
    final quote = await findRate(amount.currency, target);
    if (quote == null) {
      throw StateError(
        'No exchange rate for ${amount.currency} → $target. '
        'Add a rate in Settings or update rates first.',
      );
    }
    return amount.convertTo(target, quote.rate);
  }

  Future<({Money converted, FxQuote quote})> convertWithQuote(
    Money amount,
    String targetCurrency,
  ) async {
    final target = targetCurrency.toUpperCase();
    final quote = await findRate(amount.currency, target);
    if (quote == null) {
      throw StateError('No exchange rate for ${amount.currency} → $target');
    }
    return (converted: amount.convertTo(target, quote.rate), quote: quote);
  }

  Future<void> upsertRate({
    required String baseCurrency,
    required String quoteCurrency,
    required Decimal rate,
    String source = 'manual',
    DateTime? asOf,
  }) async {
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.exchangeRates)
        .insert(
          ExchangeRatesCompanion.insert(
            id: IdGenerator.newId(),
            baseCurrency: baseCurrency.toUpperCase(),
            quoteCurrency: quoteCurrency.toUpperCase(),
            rate: rate.toString(),
            source: Value(source),
            asOf: asOf?.toUtc() ?? now,
            createdAt: now,
          ),
        );
  }
}
