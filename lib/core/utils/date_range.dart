import 'package:intl/intl.dart';

/// A half-open range of local dates: [start] inclusive, [end] exclusive.
class DateRange {
  DateRange(this.start, this.end)
    : assert(!end.isBefore(start), 'end must not be before start');

  final DateTime start;
  final DateTime end;

  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);

  /// Number of calendar days covered by the range.
  int get dayCount => PeriodUtils.daysBetween(start, end);

  /// Last day included in the range (end - 1 day).
  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start – $end)';
}

/// Calendar helpers for weekly and monthly periods.
///
/// All calculations use local calendar dates and `DateTime(y, m, d + n)`
/// arithmetic so they stay correct across daylight saving changes.
class PeriodUtils {
  PeriodUtils._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Start of the week containing [date]. [firstWeekday] uses
  /// [DateTime.monday] (1) … [DateTime.sunday] (7). Defaults to Monday.
  static DateTime startOfWeek(
    DateTime date, {
    int firstWeekday = DateTime.monday,
  }) {
    final diff = (date.weekday - firstWeekday + 7) % 7;
    return DateTime(date.year, date.month, date.day - diff);
  }

  static DateRange weekRange(
    DateTime date, {
    int firstWeekday = DateTime.monday,
  }) {
    final start = startOfWeek(date, firstWeekday: firstWeekday);
    return DateRange(start, DateTime(start.year, start.month, start.day + 7));
  }

  static DateTime startOfMonth(DateTime date) =>
      DateTime(date.year, date.month);

  static DateRange monthRange(DateTime date) => DateRange(
    DateTime(date.year, date.month),
    DateTime(date.year, date.month + 1),
  );

  /// First day of a monthly budget cycle in [year]/[month] for a cycle that
  /// starts on [startDay] (1–31). In a month without that day the cycle
  /// starts on the month's last day (31 → 30 April, 29/30/31 → 28 or 29
  /// February). [month] may be outside 1–12; it is normalised like
  /// `DateTime(year, month)`.
  static DateTime cycleStartIn(int year, int month, int startDay) {
    assert(startDay >= 1 && startDay <= 31, 'startDay must be 1–31');
    final first = DateTime(year, month);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(
      first.year,
      first.month,
      startDay > lastDay ? lastDay : startDay,
    );
  }

  /// The monthly budget cycle containing [date] when cycles start on
  /// [startDay] of every month. Each cycle ends where the next one starts,
  /// so consecutive cycles never overlap or leave a gap and every date is
  /// in exactly one cycle. With [startDay] 1 this is [monthRange].
  static DateRange monthlyCycleRange(DateTime date, {int startDay = 1}) {
    final day = dateOnly(date);
    var start = cycleStartIn(day.year, day.month, startDay);
    if (day.isBefore(start)) {
      start = cycleStartIn(day.year, day.month - 1, startDay);
    }
    return DateRange(
      start,
      cycleStartIn(start.year, start.month + 1, startDay),
    );
  }

  /// The [count] most recent monthly budget cycles ending with the cycle
  /// containing [date], oldest first. With [startDay] 1 this is [lastMonths].
  static List<DateRange> lastMonthlyCycles(
    DateTime date,
    int count, {
    int startDay = 1,
  }) {
    final current = monthlyCycleRange(date, startDay: startDay).start;
    return List.generate(count, (i) {
      final month = current.month - (count - 1 - i);
      return DateRange(
        cycleStartIn(current.year, month, startDay),
        cycleStartIn(current.year, month + 1, startDay),
      );
    });
  }

  static DateRange dayRange(DateTime date) =>
      DateRange(dateOnly(date), DateTime(date.year, date.month, date.day + 1));

  static DateRange yearRange(DateTime date) =>
      DateRange(DateTime(date.year), DateTime(date.year + 1));

  /// The [count] most recent weeks ending with the week containing [date],
  /// oldest first.
  static List<DateRange> lastWeeks(
    DateTime date,
    int count, {
    int firstWeekday = DateTime.monday,
  }) {
    final current = startOfWeek(date, firstWeekday: firstWeekday);
    return List.generate(count, (i) {
      final offset = (count - 1 - i) * 7;
      final start = DateTime(current.year, current.month, current.day - offset);
      return DateRange(start, DateTime(start.year, start.month, start.day + 7));
    });
  }

  /// The [count] most recent months ending with the month containing [date],
  /// oldest first.
  static List<DateRange> lastMonths(DateTime date, int count) {
    return List.generate(count, (i) {
      final offset = count - 1 - i;
      final start = DateTime(date.year, date.month - offset);
      return DateRange(start, DateTime(start.year, start.month + 1));
    });
  }

  /// Every day in [range], in order.
  static List<DateTime> daysIn(DateRange range) {
    final days = <DateTime>[];
    var d = dateOnly(range.start);
    while (d.isBefore(range.end)) {
      days.add(d);
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return days;
  }

  /// Calendar days from [a] to [b] (ignores time-of-day and DST).
  static int daysBetween(DateTime a, DateTime b) {
    final ua = DateTime.utc(a.year, a.month, a.day);
    final ub = DateTime.utc(b.year, b.month, b.day);
    return ub.difference(ua).inDays;
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String weekLabel(DateRange week) {
    final f = DateFormat('d MMM');
    return '${f.format(week.start)} – ${f.format(week.lastDay)}';
  }

  static String monthLabel(DateRange month) =>
      DateFormat('MMMM yyyy').format(month.start);

  /// Label of a monthly budget cycle: the month name for a calendar month
  /// ("December 2026"), otherwise its first and last day
  /// ("15 Nov – 14 Dec 2026").
  static String cycleLabel(DateRange cycle) {
    final calendar =
        cycle.start.day == 1 &&
        cycle.end == DateTime(cycle.start.year, cycle.start.month + 1);
    if (calendar) return monthLabel(cycle);
    final last = cycle.lastDay;
    final sameYear = cycle.start.year == last.year;
    final from = DateFormat(sameYear ? 'd MMM' : 'd MMM yyyy');
    return '${from.format(cycle.start)} – '
        '${DateFormat('d MMM yyyy').format(last)}';
  }

  /// "1st", "2nd", "3rd", "4th" … "21st", "31st".
  static String ordinal(int day) {
    final teen = day % 100 >= 11 && day % 100 <= 13;
    final suffix = teen
        ? 'th'
        : switch (day % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          };
    return '$day$suffix';
  }

  static String shortMonthLabel(DateTime date) =>
      DateFormat('MMM').format(date);

  static String weekdayName(int weekday) =>
      DateFormat('EEEE').format(DateTime(2024, 1, weekday)); // 1 Jan 2024 = Mon
}
