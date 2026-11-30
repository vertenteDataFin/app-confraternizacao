import 'package:flutter_test/flutter_test.dart';
import 'package:app_mob_alimento/core/utils/date_time_utils.dart';

void main() {
  group('DateTimeUtils Tests', () {
    test('calculateMinutes returns correct duration for standard daytime intervals', () {
      // 18:00 to 22:00 -> 4 hours = 240 minutes
      expect(DateTimeUtils.calculateMinutes('18:00', '22:00'), 240);

      // 08:30 to 12:45 -> 4 hours and 15 mins = 255 minutes
      expect(DateTimeUtils.calculateMinutes('08:30', '12:45'), 255);

      // 17:00 to 18:30 -> 1 hour and 30 mins = 90 minutes
      expect(DateTimeUtils.calculateMinutes('17:00', '18:30'), 90);
    });

    test('calculateMinutes handles overnight / cross-midnight intervals correctly', () {
      // 22:00 to 02:00 -> 4 hours = 240 minutes
      expect(DateTimeUtils.calculateMinutes('22:00', '02:00'), 240);

      // 23:30 to 05:45 -> 6 hours and 15 mins = 375 minutes
      expect(DateTimeUtils.calculateMinutes('23:30', '05:45'), 375);
    });

    test('calculateMinutes handles same start and end time', () {
      expect(DateTimeUtils.calculateMinutes('18:00', '18:00'), 0);
    });

    test('formatMinutes formats minutes into human readable string', () {
      expect(DateTimeUtils.formatMinutes(0), '0min');
      expect(DateTimeUtils.formatMinutes(45), '45min');
      expect(DateTimeUtils.formatMinutes(120), '2h');
      expect(DateTimeUtils.formatMinutes(150), '2h 30min');
      expect(DateTimeUtils.formatMinutes(65), '1h 5min');
    });

    test('formatDecimalHours formats duration in decimal format', () {
      expect(DateTimeUtils.formatDecimalHours(60), '1,0h');
      expect(DateTimeUtils.formatDecimalHours(90), '1,5h');
      expect(DateTimeUtils.formatDecimalHours(150), '2,5h');
    });

    test('formatIsoDate converts YYYY-MM-DD to DD/MM/YYYY', () {
      expect(DateTimeUtils.formatIsoDate('2026-08-24'), '24/08/2026');
    });
  });
}
