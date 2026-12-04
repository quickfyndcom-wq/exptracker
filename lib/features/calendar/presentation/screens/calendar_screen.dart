import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/fin_widgets.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();
  List<String> _events = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = ref.read(appDatabaseProvider);
    final day = FinDateUtils.dateOnly(_selected);
    final bills = (await db.select(db.recurringPaymentOccurrences).get()).where(
      (b) => FinDateUtils.isSameDay(b.dueDate, day),
    );
    final income = (await db.select(db.incomeRecords).get()).where(
      (i) => FinDateUtils.isSameDay(i.expectedDate, day),
    );
    final loans = (await db.select(db.loanInstallments).get()).where(
      (l) => FinDateUtils.isSameDay(l.dueDate, day),
    );
    setState(() {
      _events = [
        ...bills.map((b) => 'Bill · ${b.status} · ${b.expectedAmountMinor}'),
        ...income.map((i) => 'Salary · ${i.status}'),
        ...loans.map((l) => 'EMI #${l.installmentNumber} · ${l.status}'),
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    return FinScaffold(
      title: 'Financial calendar',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FinCard(
            child: TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2100, 12, 31),
              focusedDay: _focused,
              selectedDayPredicate: (d) => isSameDay(d, _selected),
              onDaySelected: (selected, focused) {
                setState(() {
                  _selected = selected;
                  _focused = focused;
                });
                _load();
              },
              calendarStyle: const CalendarStyle(outsideDaysVisible: false),
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader('Activities'),
          const SizedBox(height: 8),
          if (_events.isEmpty)
            const EmptyState(
              title: 'Nothing scheduled',
              message: 'No salary, EMI, bill or remittance on this date.',
            )
          else
            ..._events.map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FinCard(child: Text(e)),
              ),
            ),
        ],
      ),
    );
  }
}
