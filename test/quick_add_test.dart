import 'package:flutter_test/flutter_test.dart';
import 'package:jadwal/data/task.dart';
import 'package:jadwal/parse/quick_add.dart';

void main() {
  final now = DateTime(2026, 11, 13, 9);

  group('parseQuickAdd', () {
    test('durasi lintas tengah malam menjadi tanggal dan jam', () {
      final result = parseQuickAdd(
        'meeting 30 menit lagi',
        now: DateTime(2026, 11, 13, 23, 45),
      );
      expect(result.title, 'Meeting');
      expect(result.date, DateTime(2026, 11, 14));
      expect(result.time, '00:15');
      expect(parseQuickAdd('jalan sejam lagi', now: now).time, '10:00');
      expect(parseQuickAdd('makan setengah jam lagi', now: now).time, '09:30');
      expect(parseQuickAdd('latihan 45 menit', now: now).time, isNull);
      expect(parseQuickAdd('coba 0 menit lagi', now: now).time, isNull);
    });

    test('pilih jadwal rutin berikutnya dan jaga tanggal yang terkunci', () {
      final gym = parseQuickAdd('gym setiap Senin jam 5 sore', now: now);
      expect(gym.title, 'Gym');
      expect(gym.repeatWeekdays, [1]);
      expect(gym.date, DateTime(2026, 11, 16));
      expect(gym.time, '17:00');
      final work = parseQuickAdd(
        'rapat tiap Senin, Rabu dan Jumat jam 8',
        now: now,
      );
      expect(work.repeatWeekdays, [1, 3, 5]);
      expect(work.date, DateTime(2026, 11, 16));
      expect(work.title, 'Rapat');
      expect(
        parseQuickAdd('obat setiap hari', now: now).repeatWeekdays,
        hasLength(7),
      );
      expect(
        parseQuickAdd('bus tiap hari kerja', now: now).repeatWeekdays,
        hasLength(5),
      );
      final locked = parseQuickAdd(
        'rapat besok setiap Senin jam 7',
        now: now,
        allowDate: false,
        allowRepeat: false,
      );
      expect(locked.title, 'Rapat besok setiap Senin');
      expect(locked.dateFound, isFalse);
      expect(locked.time, '07:00');
      expect(locked.repeatWeekdays, isEmpty);
    });

    test('prioritas dan pengingat bertahan pada proyeksi dan bisa dihapus', () {
      const task = Task(
        id: 'a',
        title: 'Minum',
        scheduledDate: '2026-11-13',
        scheduledTime: '09:30',
        isDone: false,
        createdAt: 1,
        repeatWeekdays: [5],
        important: true,
        persistent: true,
      );
      final projected = Task.fromMap(task.toMap()).occurrenceOn('2026-11-20');
      expect(projected.important, isTrue);
      expect(projected.persistent, isTrue);
      expect(projected.copyWith(clearTime: true).persistent, isFalse);
      expect(projected.copyWith(important: false).toMap()['important'], 0);
    });

    test('besok dengan jam sore', () {
      final result = parseQuickAdd('beli telur besok jam 4 sore', now: now);
      expect(result.title, 'Beli telur');
      expect(result.date, DateTime(2026, 11, 14));
      expect(result.time, '16:00');
      expect(result.dateFound, isTrue);
      expect(result.timeFound, isTrue);
    });

    test('N hari lagi tanpa jam', () {
      final result = parseQuickAdd('bayar listrik 3 hari lagi', now: now);
      expect(result.title, 'Bayar listrik');
      expect(result.date, DateTime(2026, 11, 16));
      expect(result.time, isNull);
    });

    test('lusa dengan jam 24-an', () {
      final result = parseQuickAdd('rapat lusa jam 09:00', now: now);
      expect(result.title, 'Rapat');
      expect(result.date, DateTime(2026, 11, 15));
      expect(result.time, '09:00');
    });

    test('tanpa penanda tanggal', () {
      final result = parseQuickAdd('olahraga', now: now);
      expect(result.title, 'Olahraga');
      expect(result.date, DateTime(2026, 11, 13));
      expect(result.time, isNull);
      expect(result.dateFound, isFalse);
    });

    test('jam 12 malam jadi tengah malam', () {
      final result = parseQuickAdd('jaga pos jam 12 malam', now: now);
      expect(result.title, 'Jaga pos');
      expect(result.time, '00:00');
    });

    test('jam 1 siang jadi 13.00', () {
      final result = parseQuickAdd('makan siang jam 1 siang', now: now);
      expect(result.title, 'Makan siang');
      expect(result.time, '13:00');
    });

    test('hari lampau', () {
      final result = parseQuickAdd('cuci motor kemarin', now: now);
      expect(result.title, 'Cuci motor');
      expect(result.date, DateTime(2026, 11, 12));
    });
  });

  test('dateKey selalu dua digit', () {
    expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
  });

  test('Task bolak-balik lewat map', () {
    final task = Task(
      id: 'abc',
      title: 'Bayar listrik',
      scheduledDate: '2026-11-13',
      scheduledTime: '19:30',
      notes: 'token',
      isDone: false,
      createdAt: 1,
    );
    final restored = Task.fromMap(task.toMap());
    expect(restored.title, task.title);
    expect(restored.scheduledDateTime, DateTime(2026, 11, 13, 19, 30));
    expect(restored.isDone, isFalse);
  });
}
