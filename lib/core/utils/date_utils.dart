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
