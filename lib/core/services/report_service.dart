import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../constants/enums.dart';
import '../database/app_database.dart';
import '../utils/money.dart';

class ReportService {
  ReportService(this._db);
  final AppDatabase _db;

  Future<List<Transaction>> transactionsInRange({
    required DateTime from,
    required DateTime to,
    String? currency,
    String? accountId,
    String? categoryId,
  }) async {
    final q = _db.select(_db.transactions)
      ..where((t) => t.status.equals(TransactionStatus.posted.name))
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]);
    if (currency != null) q.where((t) => t.currency.equals(currency));
    if (accountId != null) q.where((t) => t.accountId.equals(accountId));
    if (categoryId != null) q.where((t) => t.categoryId.equals(categoryId));
    final rows = await q.get();
    return rows
        .where((t) => !t.occurredAt.isBefore(from) && !t.occurredAt.isAfter(to))
        .toList();
  }

  Future<File> exportCsv({
    required DateTime from,
    required DateTime to,
    String? currency,
  }) async {
    final rows = await transactionsInRange(
      from: from,
      to: to,
      currency: currency,
    );
    final data = <List<dynamic>>[
      ['Date', 'Type', 'Amount', 'Currency', 'Merchant', 'Description'],
      ...rows.map(
        (t) => [
          t.occurredAt.toIso8601String(),
          t.type,
          Money.fromMinor(t.amountMinor, t.currency).majorAsDouble,
          t.currency,
          t.merchant ?? '',
          t.description ?? '',
        ],
      ),
    ];
    final csv = const ListToCsvConverter().convert(data);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fintrack_report.csv'));
    await file.writeAsString(csv);
    return file;
  }

  Future<File> exportExcel({
    required DateTime from,
    required DateTime to,
    String? currency,
  }) async {
    final rows = await transactionsInRange(
      from: from,
      to: to,
      currency: currency,
    );
    final excel = Excel.createExcel();
    final sheet = excel['Transactions'];
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Type'),
      TextCellValue('Amount'),
      TextCellValue('Currency'),
      TextCellValue('Merchant'),
      TextCellValue('Description'),
    ]);
    for (final t in rows) {
      sheet.appendRow([
        TextCellValue(t.occurredAt.toIso8601String()),
        TextCellValue(t.type),
        DoubleCellValue(
          Money.fromMinor(t.amountMinor, t.currency).majorAsDouble,
        ),
        TextCellValue(t.currency),
        TextCellValue(t.merchant ?? ''),
        TextCellValue(t.description ?? ''),
      ]);
    }
    final bytes = excel.encode()!;
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fintrack_report.xlsx'));
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<File> exportPdf({
    required DateTime from,
    required DateTime to,
    String? currency,
    String title = 'FinTrack Statement',
  }) async {
    final rows = await transactionsInRange(
      from: from,
      to: to,
      currency: currency,
    );
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(title, style: pw.TextStyle(fontSize: 22)),
          ),
          pw.Text(
            'Period: ${from.toIso8601String().substring(0, 10)} → '
            '${to.toIso8601String().substring(0, 10)}',
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const ['Date', 'Type', 'Amount', 'Currency', 'Note'],
            data: rows
                .map(
                  (t) => [
                    t.occurredAt.toIso8601String().substring(0, 10),
                    t.type,
                    Money.fromMinor(t.amountMinor, t.currency).format(),
                    t.currency,
                    t.description ?? t.merchant ?? '',
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fintrack_report.pdf'));
    await file.writeAsBytes(await doc.save());
    return file;
  }

  Map<String, dynamic> summaryJson(List<Transaction> rows) {
    var income = 0;
    var expense = 0;
    for (final t in rows) {
      if (t.type == TransactionType.income.name) {
        income += t.amountMinor;
      } else if (t.type == TransactionType.expense.name ||
          t.type == TransactionType.creditCardPurchase.name ||
          t.type == TransactionType.remittance.name) {
        expense += t.amountMinor;
      }
    }
    return {
      'incomeMinor': income,
      'expenseMinor': expense,
      'netMinor': income - expense,
      'count': rows.length,
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  String encodeSummary(List<Transaction> rows) => jsonEncode(summaryJson(rows));
}
