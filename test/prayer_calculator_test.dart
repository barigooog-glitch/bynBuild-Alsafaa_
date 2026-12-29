import 'package:al_safa/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PrayerCalculator', () {
    test('returns all five daily prayer entries', () {
      final date = DateTime(2026, 12, 29);
      final times = PrayerCalculator.today(36.45, 2.75, date);

      expect(times.keys.toList(), prayerNames);
      expect(times.values, hasLength(5));
      expect(times.values.every((time) => time.year == date.year), isTrue);
    });

    test('returns times in chronological order for a typical location', () {
      final times = PrayerCalculator.today(36.45, 2.75, DateTime(2026, 6, 1));
      final values = times.values.toList();

      for (var index = 1; index < values.length; index++) {
        expect(values[index].isAfter(values[index - 1]), isTrue);
      }
    });
  });
}
