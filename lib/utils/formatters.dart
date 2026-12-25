String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatIsoDate(DateTime date) {
  return '${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';
}

String formatDisplayDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final value = raw.trim();
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  if (match == null) return value;
  final rest = value.length > 10 ? value.substring(10).trim() : '';
  final date = '${match.group(1)}-${match.group(2)}-${match.group(3)}';
  return rest.isEmpty ? date : '$date $rest';
}

const weekdayNames = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

String weekdayLabel(DateTime date) => weekdayNames[date.weekday - 1];

String todayIso() => formatIsoDate(DateTime.now());

String asString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  if (value is String) return value;
  if (value is num || value is bool) return value.toString();
  return value.toString();
}

int asInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

String compactNumber(dynamic value) {
  final raw = asString(value).trim();
  return raw.isEmpty ? '—' : raw;
}

String initialsFor(String? name) {
  final value = (name ?? '').trim();
  if (value.isEmpty) return '语';
  return String.fromCharCode(value.runes.first);
}
