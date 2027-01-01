# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Get dependencies
flutter pub get

# Run the app (choose a connected device/emulator)
flutter run

# Analyze for lint/type errors
flutter analyze

# Run tests
flutter test

# Run a single test file
flutter test test/widget_test.dart

# Build for release
flutter build apk          # Android
flutter build ios          # iOS
flutter build web          # Web
```

## Architecture

This is a single-file Flutter app. **All application code lives in `lib/main.dart`**. There are no separate files, screens, models, or services: everything is co-located. Pushing to `main` deploys the web build to GitHub Pages (Flutter version pinned in `.github/workflows/deploy.yml`).

### Data Layer
- **Backend**: Supabase (URL and anon key are hardcoded in `main()`).
- **Table**: `activity_logs` with columns: `id`, `user_id`, `activity_date` (a plain `date`, no time), `type` (string), `duration` (int, minutes; 0 for rest days), `notes`.
- Write dates with `dayKey()`. Never convert to UTC first, which would shift logs to another day.
- `_subscribeToLogs()` listens to a real-time stream. Failures must never blank the screen: logs stay visible and loading retries with a growing delay.
- Stored on the device with `shared_preferences`: last seen logs (per user, removed on sign-out), tags, hidden tags, weekly goal, language, theme.

### Key Classes
- `LogLadyApp`: root `MaterialApp`, theme and locale.
- `AuthGate`: chooses between `AuthScreen`, `NewPasswordScreen` (after a reset link) and `DashboardScreen`.
- `Palette`: every colour, in light and dark; get it with `Palette.of(context)`. Style text with `inter(size, weight:, color:)`, never a bare `TextStyle` (each Inter weight is a separate font file).
- `DashboardScreen` / `_DashboardScreenState`: the main screen, with Log, Insights and History tabs in an `IndexedStack`. The Log tab is itself the form for adding: chosen activities are kept in `_entries` and saved together by `_addLogs()` for the day in `_logDay` (null means today). Its day selector and save button sit in a panel fixed above the navigation bar. `_showEditSheet()` edits an existing log; `_pickDay()` is the calendar dialog. The weekly goal shows on Insights and is set only in Settings. `_showSettings()` holds language, theme, goal and sign-out. Tests pass `previewLogs` to run it without Supabase.
- Deleting has no confirmation: `_deleteWithUndo()` deletes at once and Undo saves the log again with a new id.
- `BarChartPainter`: draws the animated trend chart.

### Localization
English and Turkish via the `translations` map and top-level `t(String key)`. All UI strings must go through `t()`; a test checks both languages have the same keys. Screens call `Localizations.localeOf(context)` in `build` so they rebuild on a language change.

### Streaks
`currentRuns()` counts logged days until more than `streakGraceDays` (10) pass without a log, and consecutive Monday-based weeks and months. The dashboard adds **legacy offsets**: `legacyStreakDays = 5000` (divided by 7 and 30 for weeks and months) and `legacyStackCount = 50` for multi-activity days. The caption under each total shows the current run without the offset.

### Activity Tags
Users can add and delete tags. Tags found in past logs are offered too, unless deleted (`_hiddenTags`). `_getActivityColor` / `_getActivityIcon` map names by `String.contains()`; rest activities use `isRestActivity()`.

### Web startup
`web/index.html` shows a splash until Flutter's first frame, with a Reload button if startup fails. Its colours copy `Palette`, and it reads the saved theme from `localStorage` (`flutter.theme_mode`). `web/sw.js` saves app files for offline use; `web/flutter_bootstrap.js` deliberately leaves out Flutter's own service worker, which would replace it.
