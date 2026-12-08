/// Small helpers for showing backend values in a readable way.
///
/// These only change how values are displayed. The full values are still
/// used everywhere for API requests and searching.
library;

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Turns a long bill number such as `BILL-6b16526468a81c8974f9242c`
/// into a short reference such as `#F9242C`.
String shortBillNumber(String billNumber) {
  final trimmed = billNumber.trim();
  if (trimmed.isEmpty) return '—';

  final withoutPrefix = trimmed.toUpperCase().startsWith('BILL-')
      ? trimmed.substring(5)
      : trimmed;

  if (withoutPrefix.length <= 8) return '#${withoutPrefix.toUpperCase()}';

  return '#${withoutPrefix.substring(withoutPrefix.length - 6).toUpperCase()}';
}

/// Formats a date as `7 Dec 2026`.
String formatShortDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

/// Formats a date range as `1 Dec – 7 Dec 2026` (or one date for one day).
String formatDateRange(DateTime start, DateTime end) {
  final sameDay =
      start.year == end.year && start.month == end.month && start.day == end.day;

  if (sameDay) return formatShortDate(start);

  if (start.year == end.year) {
    return '${start.day} ${_months[start.month - 1]} – ${formatShortDate(end)}';
  }

  return '${formatShortDate(start)} – ${formatShortDate(end)}';
}

/// First letter of a name for avatars.
String initialOf(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
}
