import 'translator.dart';

String two(int n) => n.toString().padLeft(2, '0');

/// Money is whole rupees: "LKR 3,500".
String formatLkr(int rupees) {
  final digits = rupees.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  return '${rupees < 0 ? '-' : ''}LKR $digits';
}

const englishMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _months = {
  Lang.en: englishMonths,
  Lang.si: ['ජනවාරි', 'පෙබරවාරි', 'මාර්තු', 'අප්‍රේල්', 'මැයි', 'ජූනි', 'ජූලි', 'අගෝස්තු', 'සැප්තැම්බර්', 'ඔක්තෝබර්', 'නොවැම්බර්', 'දෙසැම්බර්'],
  Lang.ta: ['ஜனவரி', 'பெப்ரவரி', 'மார்ச்', 'ஏப்ரல்', 'மே', 'ஜூன்', 'ஜூலை', 'ஓகஸ்ட்', 'செப்டெம்பர்', 'ஒக்டோபர்', 'நவம்பர்', 'டிசம்பர்'],
};
const _halves = {
  Lang.en: ['AM', 'PM'],
  Lang.si: ['පෙ.ව.', 'ප.ව.'],
  Lang.ta: ['மு.ப.', 'பி.ப.'],
};

// Everything is shown in Sri Lanka's time, whatever the phone's own. It has no daylight saving.
DateTime inColombo(DateTime time) => time.toUtc().add(const Duration(hours: 5, minutes: 30));
String dayOf(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
String colomboToday([DateTime? now]) => dayOf(inColombo(now ?? DateTime.now()));
DateTime dateOf(String day) => DateTime.utc(int.parse(day.substring(0, 4)), int.parse(day.substring(5, 7)), int.parse(day.substring(8, 10)));
String addDays(String day, int days) => dayOf(dateOf(day).add(Duration(days: days)));

const weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
String weekdayOf(String day) => weekdays[dateOf(day).weekday - 1];

String monthName(String day, Lang lang) => _months[lang]![int.parse(day.substring(5, 7)) - 1];

/// "Dec 24", for a calendar day (YYYY-MM-DD).
String formatShortDay(String day, Lang lang) {
  final number = int.parse(day.substring(8, 10));
  return lang == Lang.ta ? '$number ${monthName(day, lang)}' : '${monthName(day, lang)} $number';
}

/// "Dec 24, 2026"
String formatDay(String day, Lang lang) {
  final year = day.substring(0, 4);
  return switch (lang) {
    Lang.en => '${formatShortDay(day, lang)}, $year',
    Lang.si => '$year ${formatShortDay(day, lang)}',
    Lang.ta => '${formatShortDay(day, lang)} $year',
  };
}

String formatClock(int hour, int minute, Lang lang) {
  final half = _halves[lang]![hour < 12 ? 0 : 1];
  final clock = '${hour % 12 == 0 ? 12 : hour % 12}:${two(minute)}';
  return lang == Lang.en ? '$clock $half' : '$half $clock';
}

String formatDate(DateTime time, Lang lang) => formatDay(dayOf(inColombo(time)), lang);
String formatTime(DateTime time, Lang lang) {
  final local = inColombo(time);
  return formatClock(local.hour, local.minute, lang);
}

String formatDateTime(DateTime time, Lang lang) => '${formatDate(time, lang)}, ${formatTime(time, lang)}';

/// "2 PM" for "14:00", and "2:30 PM" when it isn't on the hour.
String formatHour(String time, Lang lang) {
  final parts = time.split(':').map(int.parse).toList();
  final clock = formatClock(parts[0], parts[1], lang);
  return parts[1] == 0 ? clock.replaceFirst(':00', '') : clock;
}

/// How long ago, briefly; a date once it's more than a week.
String formatAgo(DateTime time, Translator t, [DateTime? now]) {
  final gone = (now ?? DateTime.now()).difference(time);
  if (gone.inMinutes < 1) return t('Just now');
  if (gone.inMinutes < 60) return t.n(gone.inMinutes, '{n} minute ago', '{n} minutes ago');
  if (gone.inHours < 24) return t.n(gone.inHours, '{n} hour ago', '{n} hours ago');
  if (gone.inDays < 7) return t.n(gone.inDays, '{n} day ago', '{n} days ago');
  return formatDate(time, t.lang);
}

/// +94771234567 → 077 123 4567
String formatMobile(String? e164) {
  final digits = (e164 ?? '').replaceAll(RegExp(r'\D'), '');
  if (digits.length < 9) return e164 ?? '';
  final n = digits.substring(digits.length - 9);
  return '0${n.substring(0, 2)} ${n.substring(2, 5)} ${n.substring(5)}';
}

String formatBytes(int bytes) => bytes < 1024 * 1024 ? '${(bytes / 1024).round().clamp(1, 1024)} KB' : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

String initialsOf(String name) {
  final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
  final letters = parts.map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  return letters.isEmpty ? '?' : letters;
}

/// What part of the day it is in Sri Lanka, for greetings.
String partOfDay([DateTime? now]) {
  final hour = inColombo(now ?? DateTime.now()).hour;
  return hour < 5 ? 'night' : hour < 12 ? 'morning' : hour < 16 ? 'afternoon' : hour < 19 ? 'evening' : 'night';
}
