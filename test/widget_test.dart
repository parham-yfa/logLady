import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:log_lady/main.dart';

Map<String, dynamic> log(String date, [int? minutes = 30]) =>
    {'activity_date': date, 'type': 'Yoga', 'duration': minutes};

void main() {
  setUpAll(initializeDateFormatting);
  setUp(() => setTurkish(false));

  group('dates', () {
    test('a late-evening log keeps its own calendar day', () {
      expect(dayKey(DateTime(2026, 12, 31, 23, 59)), '2026-12-31');
      expect(dayKey(logDay(log('2026-12-31'))), '2026-12-31');
    });

    test('days picked in the calendar (UTC) keep their calendar day', () {
      expect(dayKey(DateTime.utc(2026, 3, 1)), '2026-03-01');
    });

    test('stored dates do not depend on the language', () {
      setTurkish(true);
      expect(dayKey(DateTime(2026, 8, 5)), '2026-08-05');
    });

    test('weeks start on Monday, across a year boundary', () {
      expect(startOfWeek(DateTime(2027, 1, 1)), DateTime(2026, 12, 28));
      expect(startOfWeek(DateTime(2026, 12, 28)), DateTime(2026, 12, 28));
    });
  });

  group('streaks', () {
    final now = DateTime(2027, 1, 1, 9); // A Friday

    test('no logs means no run', () {
      expect(currentRuns([], now), (daily: 0, weekly: 0, monthly: 0));
    });

    test('today not being logged yet does not break the run', () {
      final days = [DateTime(2026, 12, 31), DateTime(2026, 12, 30)];
      expect(currentRuns(days, now).daily, 2);
      expect(currentRuns([...days, DateTime(2027, 1, 1)], now).daily, 3);
    });

    test('a missed day breaks the daily run but not the weekly one', () {
      final runs = currentRuns([DateTime(2026, 12, 30), DateTime(2026, 12, 22), DateTime(2026, 12, 15)], now);
      expect(runs.daily, 0);
      expect(runs.weekly, 3);
    });

    test('a missed week and a missed month break their runs', () {
      final runs = currentRuns([DateTime(2026, 12, 29), DateTime(2026, 12, 15), DateTime(2026, 10, 5)], now);
      expect(runs.weekly, 1);
      expect(runs.monthly, 1);
    });

    test('several logs on one day count once', () {
      expect(currentRuns([DateTime(2027, 1, 1), DateTime(2027, 1, 1)], now).daily, 1);
    });
  });

  group('trends', () {
    final now = DateTime(2027, 1, 1);
    final logs = [log('2027-01-01', 20), log('2026-12-31', 40), log('2026-12-31', 5), log('2026-12-01', 60), log('2026-01-31', 99)];

    test('week', () => expect(buildTrend(logs, TrendRange.week, now).totals, [0, 0, 0, 0, 0, 45, 20]));
    test('month', () => expect(buildTrend(logs, TrendRange.month, now).totals, [60, 0, 0, 0, 65]));
    test('year leaves out months older than twelve', () {
      final trend = buildTrend(logs, TrendRange.year, now);
      expect(trend.totals, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 105, 20]);
      expect(trend.labels.last, 'Jan');
    });
    test('labels follow the language', () {
      setTurkish(true);
      expect(buildTrend(logs, TrendRange.year, now).labels.last, 'Oca');
    });
    test('a missing duration counts as zero', () {
      expect(buildTrend([log('2027-01-01', null)], TrendRange.week, now).totals.last, 0);
    });
  });

  test('only real rest activities skip the duration', () {
    expect(isRestActivity('Rest'), isTrue);
    expect(isRestActivity('rest day'), isTrue);
    expect(isRestActivity('Wrestling'), isFalse);
    expect(isRestActivity('Forest walk'), isFalse);
  });

  test('every text exists in both languages', () {
    expect(translations['tr']!.keys.toSet(), translations['en']!.keys.toSet());
  });

  testWidgets('forgot password asks for an email first', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.tap(find.text('Forgot password?'));
    await tester.pump();
    expect(find.text('Enter your email above first.'), findsOneWidget);
  });
}
