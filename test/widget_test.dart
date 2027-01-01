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

  group('day picker', () {
    final today = DateTime(2027, 1, 1);

    test('shows today and the six days before it', () {
      final days = daysAround(today, today);
      expect((days.first, days.last), (DateTime(2026, 12, 26), today));
      expect(daysAround(DateTime(2026, 12, 26), today), days);
    });

    test('goes back in whole weeks, always including the chosen day', () {
      for (var i = 0; i < 400; i++) {
        final day = DateTime(2027, 1, 1 - i);
        final days = daysAround(day, today);
        expect(days, hasLength(7));
        expect(days, contains(day));
      }
      expect(daysAround(DateTime(2026, 12, 25), today).last, DateTime(2026, 12, 25));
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

    test('the daily run counts logged days and survives ten days without a log', () {
      expect(currentRuns([DateTime(2026, 12, 22), DateTime(2026, 12, 12)], now).daily, 2);
      expect(currentRuns([DateTime(2026, 12, 21)], now).daily, 0);
    });

    test('logging today first keeps a run whose recent days are still missing', () {
      final days = [DateTime(2027, 1, 1), DateTime(2026, 12, 24), DateTime(2026, 12, 23), DateTime(2026, 12, 12)];
      expect(currentRuns(days, now).daily, 3); // The 11-day gap ends it
    });

    test('a missed day does not break the weekly run', () {
      expect(currentRuns([DateTime(2026, 12, 30), DateTime(2026, 12, 22), DateTime(2026, 12, 15)], now).weekly, 3);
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
      expect(find.textContaining('Quick add'), findsNothing);
    });

    testWidgets('all tabs and sheets fit a small phone in both languages and themes', (tester) async {
      await open(tester, logs, size: const Size(320, 568));
      for (final turkish in [false, true]) {
        setTurkish(turkish);
        appThemeMode.value = turkish ? ThemeMode.dark : ThemeMode.light;
        await tester.pumpAndSettle();
        for (final tab in ['tab_insights', 'tab_history', 'tab_log']) {
          await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(t(tab))));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(find.byTooltip(t('settings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(t('settings')));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        await tester.tapAt(const Offset(10, 5));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.calendar_month_outlined));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        await tester.tap(find.text(t('cancel')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(ListTile));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ListTile));
        await tester.pumpAndSettle();
        expect(find.text(t('edit_log')), findsOneWidget);
        await tester.tapAt(const Offset(10, 5));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        await tester.ensureVisible(find.byKey(const ValueKey('tag-Yoga')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tag-Yoga')));
        await tester.pumpAndSettle();
        expect(find.byType(FilledButton), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('tag-Yoga')));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('several activities can be saved once each has a duration, except for rest', (tester) async {
      await open(tester, logs);
      expect(find.byType(FloatingActionButton), findsNothing);
      bool canSave() => tester.widget<FilledButton>(find.byType(FilledButton)).onPressed != null;
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      expect(find.byType(FilledButton), findsNothing);
      await tap(find.byKey(const ValueKey('tag-Rest')));
      expect(canSave(), isTrue);
      await tap(find.byKey(const ValueKey('tag-Yoga')));
      expect(canSave(), isFalse);
      expect(find.text('Set minutes: Yoga'), findsOneWidget);
      await tap(find.byTooltip('5 minutes more').last);
      expect(canSave(), isTrue);
      expect(find.bySemanticsLabel('Save (2)'), findsOneWidget);
    });

    testWidgets('the chosen day is used for its logs and quick add', (tester) async {
      await open(tester, logs);
      expect(find.text('Quick add: Today'), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('day-${dayKey(DateTime(now.year, now.month, now.day - 1))}')));
      await tester.pumpAndSettle();
      expect(find.text('Quick add: Yesterday'), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(2));
    });

    testWidgets('the calendar chooses a day in one tap and can return to today', (tester) async {
      await open(tester, logs);
      Future<void> openCalendar() async {
        await tester.tap(find.byIcon(Icons.calendar_month_outlined));
        await tester.pumpAndSettle();
      }

      Finder inDialog(Finder finder) => find.descendant(of: find.byType(Dialog), matching: finder);
      await openCalendar();
      await tester.tap(inDialog(find.byIcon(Icons.chevron_left)));
      await tester.pumpAndSettle();
      await tester.tap(inDialog(find.text('15')));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.byKey(ValueKey('day-${dayKey(DateTime(now.year, now.month - 1, 15))}')), findsOneWidget);
      expect(find.text('Quick add: Today'), findsNothing);
      await openCalendar();
      await tester.tap(inDialog(find.text('Today')));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Quick add: Today'), findsOneWidget);
    });

    testWidgets('the arrows move the chosen day by a week, but not past today', (tester) async {
      await open(tester, logs);
      bool canGoLater() =>
          tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right).first).onPressed != null;
      expect(canGoLater(), isFalse);
      await tester.tap(find.byTooltip('Earlier days'));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('day-${dayKey(DateTime(now.year, now.month, now.day - 7))}')), findsOneWidget);
      expect(find.text('No logs on this day.'), findsOneWidget);
      expect(canGoLater(), isTrue);
      await tester.tap(find.byTooltip('Later days'));
      await tester.pumpAndSettle();
      expect(find.text('Quick add: Today'), findsOneWidget);
    });

    testWidgets('the weekly goal shows on Insights and only changes in Settings', (tester) async {
      await open(tester, logs);
      expect(find.text('Weekly Goal'), findsNothing);
      await tester.tap(find.text('Insights'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weekly Goal'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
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
