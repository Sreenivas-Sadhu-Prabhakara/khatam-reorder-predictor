/// Calendar days as plain integers.
///
/// A [Day] is the number of days since 1970-01-01 in the proleptic Gregorian
/// calendar, with no time of day and no time zone. Every rule in the app
/// counts whole days ("how many days until the beat?"), and an `int` makes
/// that arithmetic exact: no daylight-saving hour can turn seven days into
/// six.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

typedef Day = int;

const int _msPerDay = 86400000;

/// The calendar day of [moment] as seen on the phone's own clock.
Day dayOf(DateTime moment) =>
    DateTime.utc(
      moment.year,
      moment.month,
      moment.day,
    ).millisecondsSinceEpoch ~/
    _msPerDay;

/// The calendar date of [day], as a UTC midnight [DateTime].
DateTime dateOf(Day day) =>
    DateTime.fromMillisecondsSinceEpoch(day * _msPerDay, isUtc: true);

/// `2026-12-08`.
String isoDay(Day day) {
  final d = dateOf(day);
  final m = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-$m-$dd';
}

/// Reads `2026-12-08` (also `2026-12-8`). Returns null for anything else,
/// including dates that do not exist such as `2026-02-30`.
Day? parseIsoDay(String raw) {
  final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(raw.trim());
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  final date = DateTime.utc(y, mo, d);
  if (date.month != mo || date.day != d) return null; // rolled over
  return dayOf(date);
}

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `Tue 8 Dec`.
String shortDay(Day day) {
  final d = dateOf(day);
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

/// `Tue 8 Dec 2026`.
String longDay(Day day) => '${shortDay(day)} ${dateOf(day).year}';

/// `today`, `tomorrow`, `in 3 days`, `yesterday`, `3 days ago`.
String relativeDay(Day day, Day today) {
  final diff = day - today;
  if (diff == 0) return 'today';
  if (diff == 1) return 'tomorrow';
  if (diff == -1) return 'yesterday';
  return diff > 0 ? 'in $diff days' : '${-diff} days ago';
}
