// Display formatting that follows the user's settings (date order, clock, units, currency).
import 'package:intl/intl.dart';

import 'care.dart';

class Prefs {
  String dateFormat = 'mdy', clock = '12', unit = 'kg', currency = 'USD';
  int weekStart = 1;
}

final prefs = Prefs();

void setPrefs(Json settings) {
  prefs
    ..dateFormat = settings['dateFormat'] as String? ?? prefs.dateFormat
    ..clock = settings['clock']?.toString() ?? prefs.clock
    ..unit = settings['unit'] as String? ?? prefs.unit
    ..currency = settings['currency'] as String? ?? prefs.currency
    ..weekStart = (settings['weekStart'] as num?)?.toInt() ?? prefs.weekStart;
}

const weekdayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
const monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String weekdayName(int index, {bool short = false}) => short ? weekdayNames[index].substring(0, 3) : weekdayNames[index];

String formatTime(String time) {
  if (prefs.clock == '24') return time;
  final parts = time.split(':').map(int.parse).toList();
  final hour = parts[0] % 12 == 0 ? 12 : parts[0] % 12;
  return '$hour:${parts[1].toString().padLeft(2, '0')} ${parts[0] < 12 ? 'AM' : 'PM'}';
}

/// style: long "Tuesday, December 22" | medium "Dec 22, 2026" | short "Dec 22" | month "December 2026"
/// | weekday "Tue" | narrow "T"
String formatDate(String key, [String style = 'medium']) {
  final p = key.split('-').map(int.parse).toList();
  final longMonth = monthNames[p[1] - 1];
  final shortMonth = longMonth.substring(0, 3);
  final dayName = weekdayNames[weekday(key)];
  final iso = prefs.dateFormat == 'iso';
  final dmy = prefs.dateFormat == 'dmy';
  final day = p[2];
  switch (style) {
    case 'long':
      return iso ? '$dayName, $key' : dmy ? '$dayName $day $longMonth' : '$dayName, $longMonth $day';
    case 'short':
      return iso ? key.substring(5) : dmy ? '$day $shortMonth' : '$shortMonth $day';
    case 'month':
      return '$longMonth ${p[0]}';
    case 'weekday':
      return dayName.substring(0, 3);
    case 'narrow':
      return dayName.substring(0, 1);
    default:
      return iso ? key : dmy ? '$day $shortMonth ${p[0]}' : '$shortMonth $day, ${p[0]}';
  }
}

String relativeDay(String key, String today) {
  final days = diffDays(today, key);
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days == -1) return 'yesterday';
  return days > 0 ? 'in $days days' : '${-days} days ago';
}

String relativeMinutes(num minutes) {
  final value = minutes.round().abs();
  final text = value < 60 ? '$value min' : '${value ~/ 60} h${value % 60 != 0 ? ' ${value % 60} min' : ''}';
  return minutes >= 0 ? 'in $text' : '$text ago';
}

const kgPerLb = 0.45359237;
String trimNumber(num value, [int digits = 1]) {
  final fixed = double.parse(value.toStringAsFixed(digits));
  return fixed == fixed.roundToDouble() ? fixed.toInt().toString() : fixed.toString();
}

double toUnit(num kg, [String? unit]) => (unit ?? prefs.unit) == 'lb' ? kg / kgPerLb : kg.toDouble();
double fromUnit(num value, [String? unit]) => (unit ?? prefs.unit) == 'lb' ? value * kgPerLb : value.toDouble();
String formatWeight(num kg, [String? unit]) => '${trimNumber(toUnit(kg, unit))} ${unit ?? prefs.unit}';
String formatWeightChange(num kg, [String? unit]) =>
    '${kg > 0 ? '+' : kg < 0 ? '−' : ''}${trimNumber(toUnit(kg.abs(), unit))} ${unit ?? prefs.unit}';

String formatMoney(num amount, [String? currency]) {
  final code = currency ?? prefs.currency;
  try {
    return NumberFormat.simpleCurrency(locale: 'en_US', name: code).format(amount);
  } catch (_) {
    return '${amount.toStringAsFixed(2)} $code';
  }
}

String ordinal(int n) {
  const s = ['th', 'st', 'nd', 'rd'];
  final v = n % 100;
  if (v >= 11 && v <= 13) return '${n}th';
  final last = n % 10;
  return '$n${last < 4 ? s[last] : 'th'}';
}

String listText(List<String> items) {
  if (items.length < 2) return items.join();
  return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
}

/// "Every Monday, Wednesday and Friday at 8:30 AM, until Jan 5, 2027."
String describeSchedule(Json reminder) {
  final at = ' at ${formatTime(reminder['time'] as String)}';
  final date = reminder['date'] as String;
  String text;
  switch (reminder['repeat']) {
    case 'daily':
      text = 'Every day$at';
    case 'interval':
      final raw = (reminder['every'] as num?)?.toInt() ?? 1;
      final every = raw < 1 ? 1 : raw;
      text = every == 1 ? 'Every day$at' : 'Every $every days$at, starting ${formatDate(date, 'short')}';
    case 'weekly':
      final days = [...reminderDays(reminder)]..sort();
      final key = days.join();
      if (key == '0123456') {
        text = 'Every day$at';
      } else if (key == '12345') {
        text = 'Every weekday$at';
      } else if (key == '06') {
        text = 'Every Saturday and Sunday$at';
      } else {
        text = 'Every ${listText(days.map((d) => weekdayNames[d]).toList())}$at';
      }
    case 'monthly':
      final day = int.parse(date.substring(8));
      text = 'Every month on the ${ordinal(day)}${day > 28 ? ' (or the last day of shorter months)' : ''}$at';
    default:
      return 'Once, on ${formatDate(date, 'long')}$at.';
  }
  final until = str(reminder['until']);
  return '$text${until.isNotEmpty ? ', until ${formatDate(until)}' : ''}.';
}

/// "3 years", "7 months", "5 weeks"
String ageText(String? birthday, String today) {
  if (birthday == null || birthday.isEmpty || after(birthday, today)) return '';
  final b = birthday.split('-').map(int.parse).toList();
  final t = today.split('-').map(int.parse).toList();
  final months = (t[0] - b[0]) * 12 + (t[1] - b[1]) - (t[2] < b[2] ? 1 : 0);
  if (months >= 24) return '${months ~/ 12} years';
  if (months >= 12) return months == 12 ? '1 year' : '1 year, ${months - 12} month${months == 13 ? '' : 's'}';
  if (months >= 1) return '$months month${months == 1 ? '' : 's'}';
  final weeks = diffDays(birthday, today) ~/ 7;
  return weeks >= 1 ? '$weeks week${weeks == 1 ? '' : 's'}' : 'newborn';
}

String timeOfDay([DateTime? date]) {
  final hour = (date ?? DateTime.now()).hour;
  return hour < 5 ? 'night' : hour < 12 ? 'morning' : hour < 17 ? 'afternoon' : hour < 22 ? 'evening' : 'night';
}

double minutesUntil(String key, String time, [DateTime? now]) =>
    localDate(key, time).difference(now ?? DateTime.now()).inSeconds / 60;

String plural(int n, String word, [String? many]) => '$n ${n == 1 ? word : (many ?? '${word}s')}';
