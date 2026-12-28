import '../data/task.dart';

class QuickAddResult {
  const QuickAddResult({
    required this.title,
    required this.date,
    this.time,
    this.dateFound = false,
    this.repeatWeekdays = const [],
  });

  final String title;
  final DateTime date;
  final String? time;
  final bool dateFound;
  bool get timeFound => time != null;
  final List<int> repeatWeekdays;
}

final _dateWord = RegExp(
  r'\b(hari ini|besok|lusa|kemarin)\b',
  caseSensitive: false,
);
final _relativeDays = RegExp(
  r'\b(\d{1,3})\s*hari\s*(lagi|lalu|kemudian)?\b',
  caseSensitive: false,
);
final _relativeTime = RegExp(
  r'\b(?:(\d{1,4})\s*(menit|mnt|jam)|(setengah jam|sejam))\s+lagi\b',
  caseSensitive: false,
);
final _time = RegExp(
  r'\b(?:jam|pukul)\s*(\d{1,2})(?:[:.](\d{2}))?(?:\s*(pagi|siang|sore|malam|subuh))?\b',
  caseSensitive: false,
);
const _week = ['senin', 'selasa', 'rabu', 'kamis', 'jumat', 'sabtu', 'minggu'];
const _day = r"(?:senin|selasa|rabu|kamis|jum['’]?at|sabtu|minggu)";
final _weekday = RegExp(_day, caseSensitive: false);
final _repeat = RegExp(
  r'\b(?:setiap|tiap)\s+((?:hari\s+)?' +
      _day +
      r"(?:(?:\s*,\s*(?:dan\s+)?|\s+dan\s+)" +
      _day +
      r')*|hari kerja|hari(?!\s+ini))\b',
  caseSensitive: false,
);

String _two(int value) => value.toString().padLeft(2, '0');
String _clock(int hour, int minute) => '${_two(hour)}:${_two(minute)}';

List<int> _weekdays(String text) {
  if (text == 'hari') return const [1, 2, 3, 4, 5, 6, 7];
  if (text == 'hari kerja') return const [1, 2, 3, 4, 5];
  return _weekday
      .allMatches(text)
      .map((m) => 1 + _week.indexOf(m[0]!.replaceAll(RegExp("['’]"), '')))
      .toSet()
      .toList()
    ..sort();
}

QuickAddResult parseQuickAdd(
  String input, {
  DateTime? now,
  DateTime? initialDate,
  bool allowDate = true,
  bool allowRepeat = true,
}) {
  final clock = now ?? DateTime.now();
  final base = dateOnly(clock);
  var date = dateOnly(initialDate ?? base);
  String? time;
  var dateFound = false;
  var title = input;
  final repeat = allowRepeat ? _repeat.firstMatch(title) : null;
  final days = repeat == null
      ? const <int>[]
      : _weekdays(repeat[1]!.toLowerCase().replaceAll(RegExp(r'\s+'), ' '));
  if (repeat != null) title = title.replaceRange(repeat.start, repeat.end, ' ');

  if (allowDate) {
    final word = _dateWord.firstMatch(title);
    final relative = _relativeDays.firstMatch(title);
    if (word != null) {
      final offset = switch (word[1]!.toLowerCase()) {
        'besok' => 1,
        'lusa' => 2,
        'kemarin' => -1,
        _ => 0,
      };
      date = DateTime(base.year, base.month, base.day + offset);
      dateFound = true;
      title = title.replaceRange(word.start, word.end, ' ');
    } else if (relative != null) {
      final days =
          int.parse(relative[1]!) *
          (relative[2]?.toLowerCase() == 'lalu' ? -1 : 1);
      date = DateTime(base.year, base.month, base.day + days);
      dateFound = true;
      title = title.replaceRange(relative.start, relative.end, ' ');
    }
  }

  final absolute = _time.firstMatch(title);
  if (absolute != null) {
    var hour = int.parse(absolute[1]!);
    final minute = int.parse(absolute[2] ?? '0');
    if (hour < 24 && minute < 60) {
      switch (absolute[3]?.toLowerCase()) {
        case 'siang':
        case 'sore':
          if (hour < 12) hour += 12;
        case 'malam':
          if (hour <= 12) hour = (hour + 12) % 24;
        case 'subuh':
        case 'pagi':
          if (hour == 12) hour = 0;
      }
      time = _clock(hour, minute);
      title = title.replaceRange(absolute.start, absolute.end, ' ');
    }
  } else if (allowDate && !dateFound && days.isEmpty) {
    final relative = _relativeTime.firstMatch(title);
    if (relative != null) {
      final amount = switch (relative[3]?.toLowerCase()) {
        'setengah jam' => 30,
        'sejam' => 60,
        _ =>
          int.parse(relative[1]!) *
              (relative[2]!.toLowerCase() == 'jam' ? 60 : 1),
      };
      if (amount > 0 && amount <= 7 * 24 * 60) {
        final at = clock.add(Duration(minutes: amount));
        date = dateOnly(at);
        dateFound = true;
        time = _clock(at.hour, at.minute);
        title = title.replaceRange(relative.start, relative.end, ' ');
      }
    }
  }

  if (allowDate && days.isNotEmpty) {
    if (!dateFound && date.isBefore(base)) date = base;
    if (!dateFound &&
        date == base &&
        time != null &&
        time.compareTo(_clock(clock.hour, clock.minute)) <= 0) {
      date = DateTime(date.year, date.month, date.day + 1);
    }
    while (!days.contains(date.weekday)) {
      date = DateTime(date.year, date.month, date.day + 1);
    }
    dateFound = true;
  }
  title = title
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s,\-–—]+'), '')
      .replaceAll(RegExp(r'[\s,\-–—]+$'), '')
      .trim();
  if (title.isNotEmpty) title = title[0].toUpperCase() + title.substring(1);
  return QuickAddResult(
    title: title,
    date: date,
    time: time,
    dateFound: dateFound,
    repeatWeekdays: days,
  );
}
