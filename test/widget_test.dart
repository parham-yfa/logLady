import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  group('dashboard', () {
    final now = DateTime.now();
    Map<String, dynamic> daysAgo(int id, int days, String type, int minutes) => {
          'id': id,
          'activity_date': dayKey(DateTime(now.year, now.month, now.day - days)),
          'type': type,
          'duration': minutes,
          'notes': null,
        };

    Future<void> open(WidgetTester tester, List<Map<String, dynamic>> logs, {Size size = const Size(360, 780)}) async {
      SharedPreferences.setMockInitialValues({'weekly_goal': 100});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() => appThemeMode.value = ThemeMode.system);
      await tester.pumpWidget(LogLadyApp(home: DashboardScreen(previewLogs: logs)));
      await tester.pumpAndSettle();
    }

    late final logs = [daysAgo(1, 0, 'Yoga', 40), daysAgo(2, 1, 'Swim', 35), daysAgo(3, 1, 'Rest', 0)];

    testWidgets('streak totals keep the legacy offset', (tester) async {
      await open(tester, logs);
      expect(find.text('5,002'), findsOneWidget);
      expect(find.text('Current run: 2'), findsWidgets);
      expect(find.text('51'), findsOneWidget); // One double-session day
    });

    testWidgets('reaching the weekly goal celebrates once', (tester) async {
      Future<bool> animatesAfter(List<Map<String, dynamic>> logs) async {
        await tester.pumpWidget(LogLadyApp(home: DashboardScreen(previewLogs: logs)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500)); // Outlasts every other animation
        final running = tester.hasRunningAnimations;
        await tester.pumpAndSettle();
        return running;
      }

      final below = [daysAgo(1, 0, 'Yoga', 40)];
      final above = [...below, daysAgo(2, 0, 'Run', 70)];
      await open(tester, below);
      expect(await animatesAfter([...below]), isFalse);
      expect(await animatesAfter(above), isTrue);
      expect(await animatesAfter([...above, daysAgo(3, 0, 'Walk', 10)]), isFalse);
    });

    testWidgets('a new user sees the welcome card', (tester) async {
      await open(tester, []);
      expect(find.text('Welcome to Logland'), findsOneWidget);
      expect(find.text('Log again today'), findsNothing);
    });

    testWidgets('all tabs and sheets fit a small phone in both languages and themes', (tester) async {
      await open(tester, logs, size: const Size(320, 568));
      for (final turkish in [false, true]) {
        setTurkish(turkish);
        appThemeMode.value = turkish ? ThemeMode.dark : ThemeMode.light;
        await tester.pumpAndSettle();
        for (final tab in ['tab_insights', 'tab_history', 'tab_today']) {
          await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(t(tab))));
          await tester.pumpAndSettle();
        }
        for (final open in [find.byTooltip(t('settings')), find.byType(FloatingActionButton)]) {
          await tester.tap(open);
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsOneWidget);
          await tester.tapAt(const Offset(10, 5));
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNothing);
        }
      }
    });

    testWidgets('saving needs an activity and a duration, except for rest', (tester) async {
      await open(tester, logs);
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      Finder inSheet(Finder finder) => find.descendant(of: find.byType(BottomSheet), matching: finder);
      bool canSave() => tester.widget<FilledButton>(inSheet(find.byType(FilledButton))).onPressed != null;
      expect(canSave(), isFalse);
      await tester.tap(inSheet(find.text('Rest')));
      await tester.pumpAndSettle();
      expect(canSave(), isTrue);
      await tester.tap(inSheet(find.text('Yoga')));
      await tester.pumpAndSettle();
      expect(canSave(), isFalse);
      await tester.tap(find.byTooltip('5 minutes more'));
      await tester.pumpAndSettle();
      expect(canSave(), isTrue);
    });

    testWidgets('a swiped log comes back when deleting fails', (tester) async {
      await open(tester, logs); // Supabase isn't running here, so deleting fails.
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Swim'), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.text('Failed to delete. Please try again.'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Swim'), findsOneWidget);
    });
  });
}
