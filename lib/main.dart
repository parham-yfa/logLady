import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

// ---------------------------------------------------------
// 🚀 INITIALIZATION
// ---------------------------------------------------------
/// Fails reads and auth requests that stall (e.g. when the phone's connection is
/// still waking up) so they can be retried instead of hanging forever.
/// Writes are left alone: timing one out could make a saved log look unsaved.
class _TimeoutClient extends http.BaseClient {
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final response = _inner.send(request);
    final canTimeOut = request.method == 'GET' || request.url.path.startsWith('/auth/');
    return canTimeOut ? response.timeout(const Duration(seconds: 10)) : response;
  }

  @override
  void close() => _inner.close();
}

/// Set when the app was opened from a password reset email.
bool _openedFromResetLink = false;

/// Why an emailed link didn't work, e.g. because it expired.
String? _linkError;

/// Loads the bundled fonts before the first frame, so text isn't measured with
/// a fallback font and then cut off. Gives up quickly rather than delay startup.
Future<void> _loadFonts() async {
  try {
    await GoogleFonts.pendingFonts([
      for (final weight in [FontWeight.w400, FontWeight.w500, FontWeight.w600, FontWeight.w700, FontWeight.w800])
        GoogleFonts.inter(fontWeight: weight),
    ]).timeout(const Duration(seconds: 3));
  } catch (_) {
    // Text still shows once the fonts arrive, or in a fallback font.
  }
}

Future<void> main() async {
  // Read the link first: Flutter replaces the URL fragment once it starts.
  if (kIsWeb) {
    try {
      final link = Uri.splitQueryString(Uri.base.fragment);
      _openedFromResetLink = link['type'] == 'recovery';
      _linkError = link['error_description'];
    } catch (_) {
      // Not an emailed link.
    }
  }
  WidgetsFlutterBinding.ensureInitialized();
  final fonts = _loadFonts();
  await initializeDateFormatting();
  final prefs = await SharedPreferences.getInstance();
  setTurkish(prefs.getBool('is_turkish') ?? false);
  appThemeMode.value = ThemeMode.values.asNameMap()[prefs.getString('theme_mode')] ?? ThemeMode.system;
  
  await Supabase.initialize(
    httpClient: _TimeoutClient(),
    // Emailed links open in the browser, not in the home-screen app. The default
    // (PKCE) flow only works in the same place the link was requested from.
    authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.implicit),
    // ⚠️ REPLACE WITH YOUR ACTUAL KEYS
    url: 'https://rcizfrkctjctjgicizvz.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJjaXpmcmtjdGpjdGpnaWNpenZ6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzExNjUzODcsImV4cCI6MjA4Njc0MTM4N30.BxhUM1Tur_YKKwU40XIeqm9Mi0diO6A1f_zNoZEa6V8', 
  );

  await fonts;
  runApp(const LogLadyApp());
}

// ---------------------------------------------------------
// 🌍 LOCALIZATION ENGINE
// ---------------------------------------------------------
final ValueNotifier<bool> isTurkish = ValueNotifier(false); // Default to English

void setTurkish(bool value) {
  isTurkish.value = value;
  Intl.defaultLocale = value ? 'tr' : 'en';
}

Future<void> _setLanguage(bool turkish) async {
  setTurkish(turkish);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('is_turkish', isTurkish.value);
}

const Map<String, Map<String, String>> translations = {
  'en': {
    'good_morning': 'Good Morning Log Lady,',
    'good_afternoon': 'Good Afternoon Log Lady,',
    'good_evening': 'Good Evening Log Lady,',
    'fitness_hq': 'Logland',
    'stacking': 'Habit Stacking',
    'log_btn': 'Log Activity',
    'save': 'Save',
    'activity_label': 'Activities',
    'set_minutes': 'Set minutes',
    'custom_min': 'Custom min',
    'min': 'min',
    'mins': 'mins',
    'add_tag_title': 'Add New Tag',
    'enter_tag': 'Activity Name',
    'add': 'Add',
    'cancel': 'Cancel',
    'ok': 'OK',
    'undo': 'Undo',
    'double_sessions': 'Double sessions',
    'tip_shield': 'Rest days keep your streak going. No duration needed.',
    'notes_hint': 'Optional note...',
    'edit_log': 'Edit Log',
    'update': 'Save Changes',
    'delete': 'Delete',
    'daily': 'Daily',
    'weekly': 'Weekly',
    'monthly': 'Monthly',
    'days': 'days',
    'weeks': 'weeks',
    'months': 'months',
    'current_run': 'Current run',
    'daily_streak_desc':
        'Days with at least one log, added to your starting total. The current run restarts only when more than 10 days pass without a log, so you have time to catch up.',
    'streak_desc':
        'Consecutive weeks or months with at least one log, added to your starting total. The current run restarts after a missed week or month.',
    'stacking_desc': 'The total count of days where you performed more than one activity.',
    'delete_tag_title': 'Delete Tag',
    'delete_tag_body': 'Remove this activity tag? Your past logs are kept.',
    'date_label': 'Date',
    'error_title': 'Something went wrong',
    'error_save': 'Failed to save. Please try again.',
    'error_delete': 'Failed to delete. Please try again.',
    'error_load': 'Could not load your logs. Check your connection.',
    'error_refresh': "Can't refresh right now. Showing saved logs.",
    'error_unexpected': 'An unexpected error occurred.',
    'retry': 'Retry',
    'quick_add': 'Quick add',
    'logged': 'Logged',
    'show_all': 'Show all',
    'no_logs': 'No logs yet. Tap "Log Activity" to add your first.',
    'no_logs_day': 'No logs on this day.',
    'range_week': 'Week',
    'range_month': 'Month',
    'range_year': 'Year',
    'trend_week': 'Last 7 days (mins)',
    'trend_month': 'Last 5 weeks (mins)',
    'trend_year': 'Last 12 months (mins)',
    'format_month': 'Month',
    'format_two_weeks': '2 weeks',
    'format_week': 'Week',
    'goal_title': 'Weekly Goal',
    'goal_set': 'Set a goal',
    'goal_hint': 'Minutes per week',
    'goal_done': 'Goal reached!',
    'sign_out': 'Sign Out',
    'sign_out_body': 'Sign out of Logland on this device?',
    'welcome_back': 'Welcome back.',
    'create_your_account': 'Create your account.',
    'email': 'Email',
    'password': 'Password',
    'sign_in': 'Sign In',
    'create_account': 'Create Account',
    'no_account': "Don't have an account? ",
    'have_account': 'Already have an account? ',
    'forgot_password': 'Forgot password?',
    'enter_email_first': 'Enter your email above first.',
    'reset_sent': 'If that email has an account, a reset link is on its way.',
    'new_password': 'New password',
    'new_password_title': 'Choose a new password.',
    'password_too_short': 'Use at least 6 characters.',
    'tab_log': 'Log',
    'tab_insights': 'Insights',
    'tab_history': 'History',
    'settings': 'Settings',
    'language': 'Language',
    'theme': 'Appearance',
    'theme_system': 'Auto',
    'theme_light': 'Light',
    'theme_dark': 'Dark',
    'today': 'Today',
    'yesterday': 'Yesterday',
    'pick_date': 'Other date',
    'previous_days': 'Earlier days',
    'next_days': 'Later days',
    'daily_streak': 'Daily streak',
    'average': 'Average',
    'sessions': 'Sessions',
    'less': 'Less',
    'more': 'More',
    'calendar_hint': 'Tap a day to see its logs.',
    'swipe_hint': 'Tap a log to edit it. Swipe left to delete.',
    'deleted': 'Deleted',
    'error_undo': 'Could not restore the log. Check your connection and tap Undo again.',
    'edit_tags': 'Edit',
    'done': 'Done',
    'minus_5': '5 minutes less',
    'plus_5': '5 minutes more',
    'welcome_title': 'Welcome to Logland',
    'welcome_body': 'Log your first activity to start your run. It only takes a few seconds.',
  },
  'tr': {
    'good_morning': 'Log Lady Günaydın,',
    'good_afternoon': 'Log Lady İyi Günler,',
    'good_evening': 'Log Lady İyi Akşamlar,',
    'fitness_hq': 'Logland',
    'stacking': 'Zincirleme',
    'log_btn': 'Aktivite Ekle',
    'save': 'Kaydet',
    'activity_label': 'Aktiviteler',
    'set_minutes': 'Süre girin',
    'custom_min': 'Özel dk',
    'min': 'dk',
    'mins': 'dk',
    'add_tag_title': 'Yeni Etiket Ekle',
    'enter_tag': 'Aktivite Adı',
    'add': 'Ekle',
    'cancel': 'İptal',
    'ok': 'Tamam',
    'undo': 'Geri Al',
    'double_sessions': 'Çift antrenman',
    'tip_shield': 'Dinlenme günleri serinizi korur. Süre girmeniz gerekmez.',
    'notes_hint': 'İsteğe bağlı not...',
    'edit_log': 'Kaydı Düzenle',
    'update': 'Değişiklikleri Kaydet',
    'delete': 'Sil',
    'daily': 'Günlük',
    'weekly': 'Haftalık',
    'monthly': 'Aylık',
    'days': 'gün',
    'weeks': 'hafta',
    'months': 'ay',
    'current_run': 'Güncel seri',
    'daily_streak_desc':
        'En az bir kayıt içeren günler, başlangıç toplamınıza eklenir. Güncel seri yalnızca 10 günden uzun süre kayıt girilmezse yeniden başlar; böylece eksik günleri tamamlayabilirsiniz.',
    'streak_desc':
        'En az bir kayıt içeren ardışık hafta veya aylar, başlangıç toplamınıza eklenir. Bir hafta veya ay kaçırıldığında güncel seri yeniden başlar.',
    'stacking_desc': 'Birden fazla aktivite yaptığınız toplam gün sayısı.',
    'delete_tag_title': 'Etiketi Sil',
    'delete_tag_body': 'Bu aktivite etiketi kaldırılsın mı? Geçmiş kayıtlarınız korunur.',
    'date_label': 'Tarih',
    'error_title': 'Bir sorun oluştu',
    'error_save': 'Kayıt başarısız. Lütfen tekrar deneyin.',
    'error_delete': 'Silme başarısız. Lütfen tekrar deneyin.',
    'error_load': 'Kayıtlar yüklenemedi. Bağlantınızı kontrol edin.',
    'error_refresh': 'Şu anda yenilenemiyor. Kayıtlı veriler gösteriliyor.',
    'error_unexpected': 'Beklenmeyen bir hata oluştu.',
    'retry': 'Tekrar Dene',
    'quick_add': 'Hızlı ekle',
    'logged': 'Eklendi',
    'show_all': 'Tümünü göster',
    'no_logs': 'Henüz kayıt yok. İlk kaydınız için "Aktivite Ekle"ye dokunun.',
    'no_logs_day': 'Bu günde kayıt yok.',
    'range_week': 'Hafta',
    'range_month': 'Ay',
    'range_year': 'Yıl',
    'trend_week': 'Son 7 gün (dk)',
    'trend_month': 'Son 5 hafta (dk)',
    'trend_year': 'Son 12 ay (dk)',
    'format_month': 'Ay',
    'format_two_weeks': '2 hafta',
    'format_week': 'Hafta',
    'goal_title': 'Haftalık Hedef',
    'goal_set': 'Hedef belirle',
    'goal_hint': 'Haftalık dakika',
    'goal_done': 'Hedefe ulaşıldı!',
    'sign_out': 'Çıkış Yap',
    'sign_out_body': "Bu cihazda Logland'den çıkış yapılsın mı?",
    'welcome_back': 'Tekrar hoş geldiniz.',
    'create_your_account': 'Hesabınızı oluşturun.',
    'email': 'E-posta',
    'password': 'Şifre',
    'sign_in': 'Giriş Yap',
    'create_account': 'Hesap Oluştur',
    'no_account': 'Hesabınız yok mu? ',
    'have_account': 'Zaten hesabınız var mı? ',
    'forgot_password': 'Şifrenizi mi unuttunuz?',
    'enter_email_first': 'Önce yukarıya e-postanızı girin.',
    'reset_sent': 'Bu e-postaya ait bir hesap varsa sıfırlama bağlantısı gönderildi.',
    'new_password': 'Yeni şifre',
    'new_password_title': 'Yeni bir şifre seçin.',
    'password_too_short': 'En az 6 karakter kullanın.',
    'tab_log': 'Kayıt',
    'tab_insights': 'Analiz',
    'tab_history': 'Geçmiş',
    'settings': 'Ayarlar',
    'language': 'Dil',
    'theme': 'Görünüm',
    'theme_system': 'Otomatik',
    'theme_light': 'Açık',
    'theme_dark': 'Koyu',
    'today': 'Bugün',
    'yesterday': 'Dün',
    'pick_date': 'Başka tarih',
    'previous_days': 'Önceki günler',
    'next_days': 'Sonraki günler',
    'daily_streak': 'Günlük seri',
    'average': 'Ortalama',
    'sessions': 'Antrenman',
    'less': 'Az',
    'more': 'Çok',
    'calendar_hint': 'Kayıtlarını görmek için bir güne dokunun.',
    'swipe_hint': 'Düzenlemek için dokunun, silmek için sola kaydırın.',
    'deleted': 'Silindi',
    'error_undo': "Kayıt geri yüklenemedi. Bağlantınızı kontrol edip tekrar Geri Al'a dokunun.",
    'edit_tags': 'Düzenle',
    'done': 'Bitti',
    'minus_5': '5 dakika azalt',
    'plus_5': '5 dakika artır',
    'welcome_title': "Logland'e hoş geldiniz",
    'welcome_body': 'Serinizi başlatmak için ilk aktivitenizi ekleyin. Yalnızca birkaç saniye sürer.',
  },
};

String t(String key) => translations[isTurkish.value ? 'tr' : 'en']![key] ?? key;

// ---------------------------------------------------------
// 📅 DATES, STREAKS & TRENDS (pure functions, see test/)
// ---------------------------------------------------------

/// Calendar day as stored in the `activity_date` column, which is a plain date.
/// Never convert to UTC first: that moves late or early logs to another day.
String dayKey(DateTime d) => DateFormat('yyyy-MM-dd', 'en').format(d);

DateTime logDay(Map<String, dynamic> log) {
  final d = DateTime.parse(log['activity_date'] as String).toLocal();
  return DateTime(d.year, d.month, d.day);
}

int logMinutes(Map<String, dynamic> log) => (log['duration'] as num?)?.toInt() ?? 0;

DateTime startOfWeek(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// The seven days shown together with [day]: today and the six days before it,
/// or the same span a number of whole weeks earlier. Oldest first.
List<DateTime> daysAround(DateTime day, DateTime today) {
  // In UTC every day has 24 hours, so clock changes can't shift the count.
  final daysAgo = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(day.year, day.month, day.day))
      .inDays;
  final end = math.max(0, daysAgo) ~/ 7 * 7;
  return [for (var i = end + 6; i >= end; i--) DateTime(today.year, today.month, today.day - i)];
}

bool isRestActivity(String type) => RegExp(r'\b(rest|dinlenme)\b').hasMatch(type.toLowerCase());

/// Counts consecutive periods with a log, going back from [current]. The current
/// period may still be empty: it isn't over yet, so it doesn't break the run.
int _countRun(Set<String> logged, DateTime current, DateTime Function(DateTime) previous) {
  var period = logged.contains(dayKey(current)) ? current : previous(current);
  var run = 0;
  while (logged.contains(dayKey(period))) {
    run++;
    period = previous(period);
  }
  return run;
}

/// How long the daily streak survives without a log, leaving time to catch up.
const int streakGraceDays = 10;

/// Counts logged days, going back from [now] until more than [streakGraceDays]
/// pass without a log. Days that were skipped aren't counted.
int _countLoggedDays(Iterable<DateTime> days, DateTime now) {
  // In UTC every day has 24 hours, so clock changes can't shift the gaps.
  var later = DateTime.utc(now.year, now.month, now.day);
  final logged = days.map((d) => DateTime.utc(d.year, d.month, d.day)).where((d) => !d.isAfter(later)).toSet().toList()
    ..sort((a, b) => b.compareTo(a));
  var count = 0;
  for (final day in logged) {
    if (later.difference(day).inDays > streakGraceDays) break;
    count++;
    later = day;
  }
  return count;
}

({int daily, int weekly, int monthly}) currentRuns(Iterable<DateTime> days, DateTime now) {
  return (
    daily: _countLoggedDays(days, now),
    weekly: _countRun(
      days.map((d) => dayKey(startOfWeek(d))).toSet(),
      startOfWeek(now),
      (d) => DateTime(d.year, d.month, d.day - 7),
    ),
    monthly: _countRun(
      days.map((d) => dayKey(DateTime(d.year, d.month))).toSet(),
      DateTime(now.year, now.month),
      (d) => DateTime(d.year, d.month - 1),
    ),
  );
}

enum TrendRange { week, month, year }

/// Minutes and number of logs per day, week or month, oldest first.
({List<int> totals, List<int> counts, List<String> labels, List<DateTime> starts}) buildTrend(
  List<Map<String, dynamic>> logs,
  TrendRange range,
  DateTime now,
) {
  final (starts, bucketOf, label) = switch (range) {
    TrendRange.week => (
        [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)],
        (DateTime d) => d,
        DateFormat.E(),
      ),
    TrendRange.month => (
        [for (var i = 4; i >= 0; i--) startOfWeek(DateTime(now.year, now.month, now.day - 7 * i))],
        startOfWeek,
        DateFormat('d MMM'),
      ),
    TrendRange.year => (
        [for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i)],
        (DateTime d) => DateTime(d.year, d.month),
        DateFormat.MMM(),
      ),
  };
  final minutes = <String, int>{};
  final counts = <String, int>{};
  for (final log in logs) {
    final key = dayKey(bucketOf(logDay(log)));
    minutes[key] = (minutes[key] ?? 0) + logMinutes(log);
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return (
    totals: [for (final s in starts) minutes[dayKey(s)] ?? 0],
    counts: [for (final s in starts) counts[dayKey(s)] ?? 0],
    labels: [for (final s in starts) label.format(s)],
    starts: starts,
  );
}

// ---------------------------------------------------------
// 🎨 THEME
// ---------------------------------------------------------

/// Follows the device unless the user picks light or dark in Settings.
/// `web/index.html` reads the same saved value to colour the splash screen.
final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier(ThemeMode.system);

Future<void> _setThemeMode(ThemeMode mode) async {
  appThemeMode.value = mode;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('theme_mode', mode.name);
}

/// Every colour in the app, apart from the activity colours.
class Palette {
  const Palette._({
    required this.brightness,
    required this.background,
    required this.card,
    required this.field,
    required this.line,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.hero,
    required this.danger,
    required this.warning,
  });

  final Brightness brightness;
  final Color background, card, field, line, ink, muted, accent, onAccent, accentSoft, hero, danger, warning;

  bool get isDark => brightness == Brightness.dark;

  static const light = Palette._(
    brightness: Brightness.light,
    background: Color(0xFFF5F7F4),
    card: Color(0xFFFFFFFF),
    field: Color(0xFFEEF2EE),
    line: Color(0xFFE0E6E1),
    ink: Color(0xFF17221C),
    muted: Color(0xFF5F6B64),
    accent: Color(0xFF1F5C42),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFDCEBE2),
    hero: Color(0xFF1F5C42),
    danger: Color(0xFFB3372F),
    warning: Color(0xFFFFF0C9),
  );

  static const dark = Palette._(
    brightness: Brightness.dark,
    background: Color(0xFF0F1412),
    card: Color(0xFF181F1B),
    field: Color(0xFF232C27),
    line: Color(0xFF2B352F),
    ink: Color(0xFFECF2EE),
    muted: Color(0xFF9DABA3),
    accent: Color(0xFF72CDA0),
    onAccent: Color(0xFF0A2116),
    accentSoft: Color(0xFF24402F),
    hero: Color(0xFF1B4A36),
    danger: Color(0xFFF08D84),
    warning: Color(0xFF453A1B),
  );

  static Palette of(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? dark : light;

  BoxDecoration get cardDecoration => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: line),
      );
}

/// Use this for all text: each Inter weight is its own font file, so changing
/// only the weight of an inherited style gives fake bold.
TextStyle inter(double size, {FontWeight weight = FontWeight.w400, Color? color}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

ThemeData buildTheme(Palette p) {
  final base = ThemeData(brightness: p.brightness);
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    scaffoldBackgroundColor: p.background,
    textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: p.ink, displayColor: p.ink),
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.light.accent, brightness: p.brightness).copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.ink,
      surface: p.card,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      outline: p.line,
      outlineVariant: p.line,
      error: p.danger,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        shape: rounded,
        textStyle: inter(16, weight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.field,
      hintStyle: inter(15, color: p.muted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.accent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.card,
      selectedColor: p.accentSoft,
      side: BorderSide(color: p.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: inter(14, weight: FontWeight.w500, color: p.ink),
      showCheckmark: false,
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: rounded),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.card,
      titleTextStyle: inter(18, weight: FontWeight.w700, color: p.ink),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.accentSoft,
      height: 68,
    ),
  );
}

class LogLadyApp extends StatelessWidget {
  const LogLadyApp({super.key, this.home = const AuthGate()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([isTurkish, appThemeMode]),
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(isTurkish.value ? 'tr' : 'en'),
        supportedLocales: const [Locale('en'), Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(Palette.light),
        darkTheme: buildTheme(Palette.dark),
        themeMode: appThemeMode.value,
        // Keeps the phone's status bar icons readable in both themes.
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: Palette.of(context).isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: child!,
        ),
        home: home,
      ),
    );
  }
}

/// Switches between English and Turkish. Screens rebuild because their build
/// methods depend on the app's locale.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => _setLanguage(!isTurkish.value),
      icon: const Icon(Icons.language, size: 16),
      label: Text(Localizations.localeOf(context).languageCode.toUpperCase()),
    );
  }
}

/// Looks like the splash in `web/index.html`, so startup feels like one screen.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Logland', style: inter(28, weight: FontWeight.w800)),
            const SizedBox(height: 20),
            const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------
// 🔐 AUTH GATE
// ---------------------------------------------------------
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final StreamSubscription<AuthState> _authSubscription;
  bool _ready = false;
  bool _choosingPassword = _openedFromResetLink;

  @override
  void initState() {
    super.initState();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (state) => setState(() {
        _ready = true;
        if (state.event == AuthChangeEvent.passwordRecovery) _choosingPassword = true;
      }),
      // A failed token refresh arrives here. The user is still signed in, so
      // the current session decides what to show, not the error.
      onError: (Object _) => setState(() => _ready = true),
    );
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const SplashView();
    }
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) return const AuthScreen();
    if (_choosingPassword) {
      return NewPasswordScreen(onDone: () => setState(() => _choosingPassword = false));
    }
    return DashboardScreen(key: ValueKey(session.user.id));
  }
}

// ---------------------------------------------------------
// 🔑 AUTH SCREEN
// ---------------------------------------------------------
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isSignIn = true;
  bool _isLoading = false;
  String? _errorMessage = _linkError;
  String? _infoMessage;

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      if (_isSignIn) {
        await Supabase.instance.client.auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
      } else {
        await Supabase.instance.client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = t('error_unexpected'));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendResetLink() async {
    final email = _emailCtrl.text.trim();
    setState(() {
      _infoMessage = null;
      _errorMessage = email.isEmpty ? t('enter_email_first') : null;
      _isLoading = email.isNotEmpty;
    });
    if (email.isEmpty) return;
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : null,
      );
      if (mounted) setState(() => _infoMessage = t('reset_sent'));
    } on AuthException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = t('error_unexpected'));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // Rebuild when the language changes.
    final p = Palette.of(context);
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: inter(13, weight: FontWeight.w600, color: p.muted)),
        );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(color: p.hero, borderRadius: BorderRadius.circular(18)),
                        child: const Icon(Icons.self_improvement, color: Colors.white, size: 32),
                      ),
                      const Spacer(),
                      const LanguageButton(),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('Logland', style: inter(36, weight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(t(_isSignIn ? 'welcome_back' : 'create_your_account'), style: inter(16, color: p.muted)),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: p.cardDecoration,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        label(t('email')),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          decoration: const InputDecoration(hintText: 'you@example.com'),
                        ),
                        const SizedBox(height: 20),
                        label(t('password')),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(hintText: '••••••••'),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: p.danger.withAlpha(25),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(_errorMessage!, style: inter(13, color: p.danger)),
                          ),
                        ],
                        if (_infoMessage != null) ...[
                          const SizedBox(height: 16),
                          Text(_infoMessage!, style: inter(13, color: p.accent)),
                        ],
                        if (_isSignIn)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _isLoading ? null : _sendResetLink,
                              child: Text(t('forgot_password')),
                            ),
                          ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _isLoading ? null : _submit,
                            child: _isLoading
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(t(_isSignIn ? 'sign_in' : 'create_account')),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => setState(() {
                        _isSignIn = !_isSignIn;
                        _errorMessage = null;
                        _infoMessage = null;
                      }),
                      child: Text.rich(
                        TextSpan(
                          style: inter(14, color: p.muted),
                          children: [
                            TextSpan(text: t(_isSignIn ? 'no_account' : 'have_account')),
                            TextSpan(
                              text: t(_isSignIn ? 'create_account' : 'sign_in'),
                              style: inter(14, weight: FontWeight.w700, color: p.accent),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown after opening a password reset link.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _passwordCtrl = TextEditingController();
  bool _saving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final password = _passwordCtrl.text.trim(); // Sign-in trims too.
    if (password.length < 6) {
      setState(() => _errorMessage = t('password_too_short'));
      return;
    }
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: password));
      if (mounted) widget.onDone();
    } on AuthException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = t('error_unexpected'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // Rebuild when the language changes.
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('new_password_title'), style: inter(24, weight: FontWeight.w800)),
                const SizedBox(height: 24),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: InputDecoration(labelText: t('new_password'), errorText: _errorMessage),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 56)),
                  child: Text(t('update')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One activity being filled in, on the Log tab or the edit sheet.
class _Entry {
  _Entry(this.type, {this.minutes = 0, String notes = ''})
      : minutesText = TextEditingController(text: minutes == 0 ? '' : '$minutes'),
        notesText = TextEditingController(text: notes);

  String type;
  int minutes;
  final TextEditingController minutesText;
  final TextEditingController notesText;

  bool get isComplete => minutes > 0 || isRestActivity(type);

  String? get notes => notesText.text.trim().isEmpty ? null : notesText.text.trim();

  void setMinutes(int value) {
    minutes = math.max(0, value);
    minutesText.text = minutes == 0 ? '' : '$minutes';
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.previewLogs});

  /// Shows these logs without connecting to Supabase. For tests.
  @visibleForTesting
  final List<Map<String, dynamic>>? previewLogs;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with TickerProviderStateMixin {
  // ---------------------------------------------------------
  // 🎛️ CONFIGURATION: LEGACY STARTING POINTS
  // ---------------------------------------------------------
  static const int legacyStreakDays = 5000; // Added to every streak total
  static const int legacyStackCount = 50; // Double-session days before the app

  // ---------------------------------------------------------
  // 📊 STATE VARIABLES
  // ---------------------------------------------------------
  static const int _insightsTab = 1;
  static const int _historyTab = 2;
  int _tab = 0;
  DateTime? _logDay; // Day chosen on the Log tab; null means today
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  CalendarFormat _calendarFormat = CalendarFormat.week;
  TrendRange _trendRange = TrendRange.week;
  int? _selectedBar; // Tapped bar in the trend chart
  int _weeklyGoal = 0; // Minutes; 0 means no goal set
  final List<_Entry> _entries = []; // Chosen on the Log tab but not saved yet
  bool _editingTags = false;
  bool _saving = false;
  bool? _goalReached; // null until logs have come from the server

  // Default Tags
  List<String> _activityTags = ['Yoga', 'HIIT', 'Walk', 'Run', 'Pilates', 'Weights', 'Swim', 'Rest'];
  // Deleted tags that past logs still use, so they aren't offered again.
  Set<String> _hiddenTags = {};

  late final String _userId = widget.previewLogs != null ? 'preview' : Supabase.instance.client.auth.currentUser!.id;
  String get _cacheKey => 'logs_cache_$_userId';

  List<Map<String, dynamic>>? _logs; // null until loaded from the cache or server
  StreamSubscription<List<Map<String, dynamic>>>? _logSubscription;
  Timer? _retryTimer;
  int _retryCount = 0;
  bool _loadFailed = false;
  bool _realtimeFailed = false;
  int _lastLogCount = -1;
  final Set<dynamic> _deletedIds = {};

  /// Runs once each time the weekly goal is reached.
  late final AnimationController _celebration =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late AnimationController _chartController;
  late Animation<double> _chartAnimation;

  @override
  void initState() {
    super.initState();
    _chartController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _chartAnimation = CurvedAnimation(parent: _chartController, curve: Curves.easeOutQuart);
    _chartController.forward();
    _logs = widget.previewLogs;
    _loadSaved();
    if (widget.previewLogs == null) _subscribeToLogs();
  }

  @override
  void didUpdateWidget(DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.previewLogs == null) return;
    _logs = widget.previewLogs;
    _checkGoal();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _logSubscription?.cancel();
    _chartController.dispose();
    _celebration.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------
  // 💾 LOADING & SAVING
  // ---------------------------------------------------------

  /// Loads what is stored on this device: tags, goal, and the last seen logs,
  /// which are shown until the server answers.
  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>>? cachedLogs;
    try {
      final cached = prefs.getString(_cacheKey);
      if (cached != null) cachedLogs = (jsonDecode(cached) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      // Unreadable cache: wait for the server instead.
    }
    if (!mounted) return;
    setState(() {
      _activityTags = prefs.getStringList('activity_tags') ?? _activityTags;
      _hiddenTags = (prefs.getStringList('hidden_tags') ?? []).toSet();
      _weeklyGoal = prefs.getInt('weekly_goal') ?? 0;
      _logs ??= cachedLogs;
    });
    // The server answered before the goal was known.
    if (_goalReached != null) _checkGoal(celebrate: false);
  }

  Future<void> _cacheLogs(List<Map<String, dynamic>> logs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(logs));
    } catch (_) {
      // Storage full or blocked. The app works without the cache.
    }
  }

  Future<void> _saveTags() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('activity_tags', _activityTags);
    await prefs.setStringList('hidden_tags', _hiddenTags.toList());
  }

  /// (Re)loads the logs and listens for live changes. Logs already on screen
  /// stay there while this runs, and if it fails.
  void _subscribeToLogs() {
    _retryTimer?.cancel();
    _logSubscription?.cancel();
    _realtimeFailed = false;
    _logSubscription = Supabase.instance.client
        .from('activity_logs')
        .stream(primaryKey: ['id'])
        .eq('user_id', _userId)
        .order('activity_date', ascending: false)
        .listen(
          (logs) {
            setState(() {
              _logs = logs;
              _loadFailed = false;
              _retryCount = 0;
            });
            _cacheLogs(logs);
            _checkGoal();
          },
          // Live updates failed. Supabase rejoins by itself, and a failed load
          // also closes the stream, which is handled in onDone.
          onError: (Object _) => _realtimeFailed = true,
          onDone: _scheduleRetry,
        );
  }

  List<Map<String, dynamic>> _visible(List<Map<String, dynamic>> logs) =>
      logs.where((e) => !_deletedIds.contains(e['id'])).toList();

  int _minutesThisWeek(List<Map<String, dynamic>> logs) {
    final weekStart = startOfWeek(DateTime.now());
    return logs.where((log) => !logDay(log).isBefore(weekStart)).fold(0, (sum, log) => sum + logMinutes(log));
  }

  /// Celebrates when new logs take this week's minutes past the goal.
  void _checkGoal({bool celebrate = true}) {
    final minutes = _minutesThisWeek(_visible(_logs ?? []));
    final reached = _weeklyGoal > 0 && minutes >= _weeklyGoal;
    if (celebrate && reached && _goalReached == false && !MediaQuery.disableAnimationsOf(context)) {
      HapticFeedback.mediumImpact();
      _celebration.forward(from: 0);
    }
    _goalReached = reached;
  }

  void _scheduleRetry() {
    if (!mounted) return;
    setState(() => _loadFailed = true);
    final seconds = math.min(30, 2 << math.min(_retryCount++, 4)); // 2, 4, 8, 16, 30...
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: seconds), _subscribeToLogs);
  }

  void _retryNow() {
    setState(() => _loadFailed = false);
    _subscribeToLogs();
  }

  /// Without live updates a saved change would not show up, so reload instead.
  void _reloadIfNotLive() {
    if (mounted && _realtimeFailed) _subscribeToLogs();
  }

  /// Adds logs on the chosen day, with an undo in case it was a mistake.
  Future<bool> _addLogs(List<({String type, int minutes, String? notes})> items) async {
    if (_saving) return false;
    setState(() => _saving = true);
    final day = dayKey(_logDay ?? DateTime.now());
    try {
      // One request, so either every activity is saved or none is.
      final saved = await Supabase.instance.client.from('activity_logs').insert([
        for (final item in items)
          {
            'activity_date': day,
            'type': item.type,
            'duration': item.minutes,
            'notes': item.notes,
            'user_id': _userId,
          },
      ]).select('id');
      HapticFeedback.lightImpact();
      if (!mounted) return true;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('${t('logged')}: ${items.map((item) => _activitySummary(item.type, item.minutes)).join(', ')}'),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(label: t('undo'), onPressed: () => _deleteLogs([for (final row in saved) row['id']])),
        ));
      _reloadIfNotLive();
      return true;
    } catch (e) {
      if (mounted) _showInfoDialog(t('error_title'), t('error_save'));
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveEntries() async {
    final saving = [..._entries];
    final saved = await _addLogs([
      for (final entry in saving) (type: entry.type, minutes: entry.minutes, notes: entry.notes),
    ]);
    // The day stays chosen, ready for more.
    if (saved && mounted) setState(() => _entries.removeWhere(saving.contains));
  }

  /// Hides the logs right away, and brings them back if deleting fails.
  Future<bool> _deleteLogs(List<dynamic> ids) async {
    setState(() => _deletedIds.addAll(ids));
    try {
      await Supabase.instance.client.from('activity_logs').delete().inFilter('id', ids);
      return true;
    } catch (e) {
      // A swiped tile must leave the screen for a frame before it can return.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) {
        setState(() => _deletedIds.removeAll(ids));
        _showInfoDialog(t('error_title'), t('error_delete'));
      }
      return false;
    }
  }

  Future<void> _deleteWithUndo(Map<String, dynamic> log) async {
    if (await _deleteLogs([log['id']]) && mounted) _offerRestore(log);
  }

  void _offerRestore(Map<String, dynamic> log, {String? message}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message ?? '${t('deleted')}: ${_activitySummary(log['type'].toString(), logMinutes(log))}'),
        // A failed restore stays up: it's the only way to get the log back.
        duration: message == null ? const Duration(seconds: 6) : const Duration(minutes: 5),
        persist: false,
        action: SnackBarAction(label: t('undo'), onPressed: () => _restoreLog(log)),
      ));
  }

  /// Saves a deleted log again. It gets a new id.
  Future<void> _restoreLog(Map<String, dynamic> log) async {
    try {
      await Supabase.instance.client.from('activity_logs').insert({
        'activity_date': dayKey(logDay(log)),
        'type': log['type'],
        'duration': log['duration'],
        'notes': log['notes'],
        'user_id': _userId,
      });
      _reloadIfNotLive();
    } catch (e) {
      if (mounted) _offerRestore(log, message: t('error_undo'));
    }
  }

  Future<void> _signOut() async {
    if (!await _confirm(t('sign_out'), t('sign_out_body'), t('sign_out'))) return;
    final prefs = await SharedPreferences.getInstance();
    await _logSubscription?.cancel(); // So no late update refills the cache.
    await prefs.remove(_cacheKey);
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      // Offline: this device is signed out even if the server wasn't told.
    }
  }

  // ---------------------------------------------------------
  // 💬 DIALOGS (these appear above bottom sheets, unlike snack bars)
  // ---------------------------------------------------------
  Future<bool> _confirm(String title, String message, String action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action, style: inter(14, weight: FontWeight.w600, color: Palette.of(c).danger)),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  void _showInfoDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(t('ok')))],
      ),
    );
  }

  Future<String?> _askForText({
    required String title,
    required String hint,
    required String action,
    String initial = '',
    TextInputType? keyboardType,
  }) {
    var text = initial;
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          keyboardType: keyboardType,
          decoration: InputDecoration(hintText: hint),
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, text.trim()), child: Text(action)),
        ],
      ),
    );
  }

  /// A calendar where tapping a day chooses it at once. Dots mark logged days.
  Future<DateTime?> _pickDay(DateTime selected) {
    final now = DateTime.now();
    final logged = _visible(_logs ?? []).map((log) => dayKey(logDay(log))).toSet();
    return showDialog<DateTime>(
      context: context,
      builder: (c) {
        final p = Palette.of(c);
        final text = inter(14, weight: FontWeight.w500, color: p.ink);
        final faded = inter(14, color: p.muted.withAlpha(130));
        return Dialog(
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TableCalendar<bool>(
                    locale: isTurkish.value ? 'tr' : 'en',
                    firstDay: DateTime.utc(2020, 1, 1),
                    // Logs already dated in the future must stay editable.
                    lastDay: selected.isAfter(now) ? selected : now,
                    focusedDay: selected,
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    availableGestures: AvailableGestures.horizontalSwipe,
                    sixWeekMonthsEnforced: true, // Keeps the buttons below in place
                    rowHeight: 44,
                    daysOfWeekHeight: 24,
                    daysOfWeekStyle: DaysOfWeekStyle(
                      weekdayStyle: inter(12, color: p.muted),
                      weekendStyle: inter(12, color: p.muted),
                    ),
                    headerStyle: HeaderStyle(
                      titleCentered: true,
                      formatButtonVisible: false,
                      titleTextStyle: inter(15, weight: FontWeight.w600, color: p.ink),
                      leftChevronIcon: Icon(Icons.chevron_left, color: p.muted),
                      rightChevronIcon: Icon(Icons.chevron_right, color: p.muted),
                    ),
                    calendarStyle: CalendarStyle(
                      defaultTextStyle: text,
                      weekendTextStyle: text,
                      outsideTextStyle: faded,
                      disabledTextStyle: faded,
                      todayTextStyle: text,
                      selectedTextStyle: inter(14, weight: FontWeight.w700, color: p.onAccent),
                      selectedDecoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      todayDecoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: p.accent, width: 1.5),
                      ),
                      markerDecoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                      markerSize: 5,
                    ),
                    eventLoader: (day) => [if (logged.contains(dayKey(day))) true],
                    selectedDayPredicate: (day) => isSameDay(day, selected),
                    onDaySelected: (day, _) => Navigator.pop(c, DateTime(day.year, day.month, day.day)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.pop(c, DateTime(now.year, now.month, now.day)),
                        icon: const Icon(Icons.today, size: 18),
                        label: Text(t('today')),
                      ),
                      TextButton(onPressed: () => Navigator.pop(c), child: Text(t('cancel'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _editGoal() async {
    final text = await _askForText(
      title: t('goal_title'),
      hint: t('goal_hint'),
      action: t('ok'),
      initial: _weeklyGoal > 0 ? '$_weeklyGoal' : '',
      keyboardType: TextInputType.number,
    );
    if (text == null || !mounted) return;
    setState(() => _weeklyGoal = math.max(0, int.tryParse(text) ?? 0));
    if (_goalReached != null) _checkGoal(celebrate: false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('weekly_goal', _weeklyGoal);
  }

  Future<String?> _addTag() async {
    final tag = await _askForText(title: t('add_tag_title'), hint: t('enter_tag'), action: t('add'));
    if (tag == null || tag.isEmpty || !mounted) return null;
    setState(() {
      _hiddenTags.remove(tag);
      if (!_activityTags.contains(tag)) _activityTags = [..._activityTags, tag];
    });
    await _saveTags();
    return tag;
  }

  Future<bool> _removeTag(String tag) async {
    if (!await _confirm(t('delete_tag_title'), t('delete_tag_body'), t('delete')) || !mounted) return false;
    setState(() {
      _activityTags = _activityTags.where((other) => other != tag).toList();
      _hiddenTags.add(tag);
    });
    await _saveTags();
    return true;
  }

  // ---------------------------------------------------------
  // 🖼️ MAIN SCREEN
  // ---------------------------------------------------------
  Palette get _p => Palette.of(context);

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // Rebuild when the language changes.
    final loadedLogs = _logs;
    if (loadedLogs == null) return _buildLoadingScreen();

    final logs = _visible(loadedLogs);
    if (logs.length != _lastLogCount) {
      _lastLogCount = logs.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _chartController.forward(from: 0);
      });
    }

    final logsByDay = <String, List<Map<String, dynamic>>>{};
    for (final log in logs) {
      logsByDay.putIfAbsent(dayKey(logDay(log)), () => []).add(log);
    }

    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _tab,
              children: [
                _buildLogTab(logs, logsByDay),
                _buildInsightsTab(logs, logsByDay),
                _buildHistoryTab(logsByDay),
              ],
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _LeavesPainter(_celebration, [_p.accent, _p.hero, const Color(0xFFD9A441)])),
            ),
          ),
        ],
      ),
      // The Log tab is itself the form for adding logs.
      floatingActionButton: _tab == 0 ? null : FloatingActionButton.extended(
        onPressed: _startLogging,
        backgroundColor: _p.accent,
        foregroundColor: _p.onAccent,
        elevation: 2,
        icon: const Icon(Icons.add),
        label: Text(t('log_btn'), style: inter(16, weight: FontWeight.w600, color: _p.onAccent)),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_tab == 0 && _pinLogPanel) _buildLogPanel(logsByDay),
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: _p.line))),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _openTab,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.edit_calendar_outlined),
                  selectedIcon: const Icon(Icons.edit_calendar),
                  label: t('tab_log'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.insights_outlined),
                  selectedIcon: const Icon(Icons.insights),
                  label: t('tab_insights'),
                ),
                NavigationDestination(icon: const Icon(Icons.history), label: t('tab_history')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openTab(int tab) {
    if (tab == _insightsTab && _tab != tab) _chartController.forward(from: 0);
    setState(() => _tab = tab);
  }

  /// Opens the Log tab, on the calendar's day when one is chosen on Insights.
  void _startLogging() {
    final day = _selectedDay;
    if (_tab == _insightsTab && day != null) _selectLogDay(day);
    _openTab(0);
  }

  /// A scrolling tab, kept to a readable width on large screens.
  /// [bottomSpace] keeps the last item clear of the floating button.
  Widget _tabView(List<Widget> slivers, {double bottomSpace = 96}) {
    return LayoutBuilder(
      builder: (context, constraints) => CustomScrollView(
        primary: false, // All tabs stay alive, so they can't share a controller.
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              math.max(20, (constraints.maxWidth - 600) / 2),
              0,
              math.max(20, (constraints.maxWidth - 600) / 2),
              bottomSpace,
            ),
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // 🌱 LOG
  // ---------------------------------------------------------
  Widget _buildLogTab(List<Map<String, dynamic>> logs, Map<String, List<Map<String, dynamic>>> logsByDay) {
    final hour = DateTime.now().hour;
    final greeting = hour >= 5 && hour < 12
        ? 'good_morning'
        : hour >= 12 && hour < 18
            ? 'good_afternoon'
            : 'good_evening';
    final day = _logDay ?? DateTime.now();
    final dayLogs = logsByDay[dayKey(day)] ?? [];
    final runs = currentRuns(logs.map(logDay), DateTime.now());
    final stacks = legacyStackCount + logsByDay.values.where((day) => day.length > 1).length;
    return _tabView([
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(t('fitness_hq'), subtitle: t(greeting)),
            if (logs.isEmpty) ...[_buildWelcomeCard(), const SizedBox(height: 12)],
            _buildStreakHero(runs.daily),
            const SizedBox(height: 12),
            _buildStatsCard(runs.weekly, runs.monthly, stacks),
            const SizedBox(height: 12),
            _buildActivityForm(logs),
            if (!_pinLogPanel) _buildLogPanel(logsByDay),
            if (logs.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildQuickLog(logs, day),
              _buildDayHeader(day, dayLogs),
              if (dayLogs.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(t('no_logs_day'), style: inter(14, color: _p.muted)),
                ),
              for (final log in dayLogs) _buildLogTile(log),
            ],
          ],
        ),
      ),
    ], bottomSpace: 20);
  }

  /// Choose activities, then give each a duration and optional notes.
  Widget _buildActivityForm(List<Map<String, dynamic>> logs) {
    final chosen = {for (final entry in _entries) entry.type};
    final pastTags = logs.map((log) => log['type'].toString()).toSet();

    void toggle(String tag) => setState(() {
          if (chosen.contains(tag)) {
            _entries.removeWhere((entry) => entry.type == tag);
          } else {
            _entries.add(_Entry(tag));
          }
        });

    Future<void> remove(String tag) async {
      if (await _removeTag(tag) && mounted) setState(() => _entries.removeWhere((entry) => entry.type == tag));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            children: [
              Expanded(child: Text(t('activity_label'), style: inter(16, weight: FontWeight.w700))),
              TextButton(
                onPressed: () => setState(() => _editingTags = !_editingTags),
                child: Text(t(_editingTags ? 'done' : 'edit_tags')),
              ),
            ],
          ),
        ),
        _buildTagGrid(
          _p,
          tags: {..._activityTags, ...pastTags.difference(_hiddenTags), ...chosen},
          chosen: chosen,
          deleting: _editingTags,
          onTap: _editingTags ? remove : toggle,
          onLongPress: remove,
          onAdd: () async {
            final tag = await _addTag();
            if (tag == null || !mounted || _entries.any((entry) => entry.type == tag)) return;
            setState(() => _entries.add(_Entry(tag)));
          },
        ),
        const SizedBox(height: 12),
        for (final entry in _entries)
          _buildEntryCard(_p, entry, update: setState, onRemove: () => toggle(entry.type)),
      ],
    );
  }

  /// On very low screens, such as a phone on its side, a fixed panel would leave
  /// no room for the page, so it scrolls along instead.
  bool get _pinLogPanel => MediaQuery.sizeOf(context).height >= 500;

  /// The day selector and the save button, within reach of the thumb.
  Widget _buildLogPanel(Map<String, List<Map<String, dynamic>>> logsByDay) {
    final incomplete = _entries.where((entry) => !entry.isComplete).firstOrNull;
    final count = _entries.length > 1 ? ' (${_entries.length})' : '';
    return Material(
      color: _p.card,
      shape: Border(top: BorderSide(color: _p.line)),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDayPicker(_logDay ?? DateTime.now(), logsByDay),
                if (_entries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving || incomplete != null ? null : _saveEntries,
                        child: _saving
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : incomplete != null
                                ? Text(
                                    '${t('set_minutes')}: ${incomplete.type}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                // The log is an inside joke: keep it.
                                : Semantics(
                                    label: '${t('save')}$count',
                                    excludeSemantics: true,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CustomPaint(size: const Size(46, 26), painter: _LogPainter(_p.onAccent)),
                                        if (count.isNotEmpty) Text(count),
                                      ],
                                    ),
                                  ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(String title, {String? subtitle}) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 0, 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle != null) Text(subtitle, style: inter(14, color: _p.muted)),
                    Text(title, style: inter(28, weight: FontWeight.w800)),
                  ],
                ),
              ),
              IconButton(
                tooltip: t('settings'),
                onPressed: _showSettings,
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
        ),
        if (_loadFailed) _buildRefreshFailedBanner(),
      ],
    );
  }

  Widget _buildRefreshFailedBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(color: _p.warning, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 18),
          const SizedBox(width: 12),
          Expanded(child: Text(t('error_refresh'), style: inter(13))),
          TextButton(onPressed: _retryNow, child: Text(t('retry'))),
        ],
      ),
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: _p.cardDecoration,
      child: Column(
        children: [
          Icon(Icons.self_improvement, size: 48, color: _p.accent),
          const SizedBox(height: 12),
          Text(t('welcome_title'), textAlign: TextAlign.center, style: inter(20, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(t('welcome_body'), textAlign: TextAlign.center, style: inter(14, color: _p.muted)),
        ],
      ),
    );
  }

  /// A number that counts up to its value, unless the device asks for less motion.
  Widget _countUp(int value, TextStyle style) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: _motion(900),
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => Text(NumberFormat.decimalPattern().format(shown), style: style),
    );
  }

  Duration _motion(int milliseconds) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: milliseconds);

  Widget _buildStreakHero(int run) {
    const soft = Color(0xFFCFE5D9);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
      decoration: BoxDecoration(color: _p.hero, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.local_fire_department, size: 20, color: Color(0xFFF2B866)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t('daily_streak'), style: inter(14, weight: FontWeight.w600, color: soft))),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      _countUp(legacyStreakDays + run, inter(44, weight: FontWeight.w800, color: Colors.white)),
                      const SizedBox(width: 8),
                      Text(t('days'), style: inter(18, weight: FontWeight.w600, color: soft)),
                    ],
                  ),
                ),
                Text('${t('current_run')}: $run', style: inter(14, weight: FontWeight.w500, color: soft)),
              ],
            ),
          ),
          IconButton(
            tooltip: t('daily_streak'),
            icon: const Icon(Icons.info_outline, size: 18, color: soft),
            onPressed: () => _showInfoDialog(t('daily_streak'), t('daily_streak_desc')),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard(int weeklyRun, int monthlyRun, int stacks) {
    Widget stat(String title, int value, String unit, String caption, String description) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _showInfoDialog(title, description),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: inter(12, weight: FontWeight.w600, color: _p.muted)),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        _countUp(value, inter(24, weight: FontWeight.w700)),
                        if (unit.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text(unit, style: inter(12, weight: FontWeight.w500, color: _p.muted)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(caption, maxLines: 2, style: inter(12, color: _p.muted)),
                ],
              ),
            ),
          ),
        );
    final divider = VerticalDivider(width: 1, indent: 16, endIndent: 16, color: _p.line);
    return Container(
      decoration: _p.cardDecoration,
      child: Material(
        type: MaterialType.transparency,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              stat(t('weekly'), legacyStreakDays ~/ 7 + weeklyRun, t('weeks'), '${t('current_run')}: $weeklyRun', t('streak_desc')),
              divider,
              stat(t('monthly'), legacyStreakDays ~/ 30 + monthlyRun, t('months'), '${t('current_run')}: $monthlyRun', t('streak_desc')),
              divider,
              stat(t('stacking'), stacks, '', t('double_sessions'), t('stacking_desc')),
            ],
          ),
        ),
      ),
    );
  }

  void _selectLogDay(DateTime day) =>
      setState(() => _logDay = isSameDay(day, DateTime.now()) ? null : DateTime(day.year, day.month, day.day));

  /// Chooses the day that new logs go to. The arrows move a whole week, and the
  /// title opens a calendar for days further back.
  Widget _buildDayPicker(DateTime day, Map<String, List<Map<String, dynamic>>> logsByDay) {
    final now = DateTime.now();
    final days = daysAround(day, now);
    final firstDay = DateTime(2020);
    final weekBefore = DateTime(day.year, day.month, day.day - 7);
    final range = DateFormat('d MMM');
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: t('previous_days'),
              onPressed: weekBefore.isBefore(firstDay) ? null : () => _selectLogDay(weekBefore),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: () async {
                  final picked = await _pickDay(day);
                  if (picked != null && mounted) _selectLogDay(picked);
                },
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(
                  '${range.format(days.first)} – ${range.format(days.last)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: t('next_days'),
              onPressed: isSameDay(days.last, now)
                  ? null
                  : () => _selectLogDay(DateTime(day.year, day.month, day.day + 7)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in days)
              Expanded(
                child: _buildDayCell(
                  d,
                  selected: isSameDay(d, day),
                  logged: logsByDay.containsKey(dayKey(d)),
                  isToday: isSameDay(d, now),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDayCell(DateTime day, {required bool selected, required bool logged, required bool isToday}) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${DateFormat.yMMMMEEEEd().format(day)}${logged ? ', ${t('logged')}' : ''}',
      excludeSemantics: true,
      onTap: () => _selectLogDay(day),
      child: InkWell(
        key: ValueKey('day-${dayKey(day)}'),
        onTap: () => _selectLogDay(day),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Text(
                DateFormat.E().format(day),
                maxLines: 1,
                style: inter(11, weight: isToday ? FontWeight.w700 : FontWeight.w400, color: isToday ? _p.ink : _p.muted),
              ),
              const SizedBox(height: 4),
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? _p.accent : _p.field,
                  shape: BoxShape.circle,
                  border: isToday && !selected ? Border.all(color: _p.accent, width: 1.5) : null,
                ),
                child: Text(
                  '${day.day}',
                  style: inter(14, weight: FontWeight.w600, color: selected ? _p.onAccent : _p.ink),
                ),
              ),
              const SizedBox(height: 4),
              // Marks days that already have a log.
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: logged ? _p.accent : Colors.transparent, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One-tap repeats of the most recent distinct activities.
  Widget _buildQuickLog(List<Map<String, dynamic>> logs, DateTime day) {
    final recent = logs.map((log) => (log['type'].toString(), logMinutes(log))).toSet().take(4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text('${t('quick_add')}: ${_dayTitle(day)}', style: inter(14, weight: FontWeight.w600)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (type, duration) in recent)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Icon(_getActivityIcon(type), size: 18, color: _getActivityColor(type)),
                    label: Text(_activitySummary(type, duration)),
                    onPressed: _saving ? null : () => _addLogs([(type: type, minutes: duration, notes: null)]),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Progress towards the weekly goal, which is set in Settings.
  Widget _buildGoalCard(List<Map<String, dynamic>> logs) {
    final minutes = _minutesThisWeek(logs);
    final reached = minutes >= _weeklyGoal;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: _p.cardDecoration,
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              fit: StackFit.expand,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: math.min(1, minutes / _weeklyGoal)),
                  duration: _motion(900),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, _) => CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    color: _p.accent,
                    backgroundColor: _p.field,
                  ),
                ),
                Center(
                  child: reached
                      ? Icon(Icons.check_rounded, size: 32, color: _p.accent)
                      : Text('${minutes * 100 ~/ _weeklyGoal}%', style: inter(16, weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('goal_title'), style: inter(13, weight: FontWeight.w600, color: _p.muted)),
                const SizedBox(height: 4),
                Text('$minutes / $_weeklyGoal ${t('mins')}', style: inter(18, weight: FontWeight.w700)),
                if (reached) Text(t('goal_done'), style: inter(13, weight: FontWeight.w600, color: _p.accent)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // 📈 INSIGHTS
  // ---------------------------------------------------------
  Widget _buildInsightsTab(List<Map<String, dynamic>> logs, Map<String, List<Map<String, dynamic>>> logsByDay) {
    final selectedDay = _selectedDay;
    final dayLogs = selectedDay == null ? const <Map<String, dynamic>>[] : logsByDay[dayKey(selectedDay)] ?? [];
    return _tabView([
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(t('tab_insights')),
            if (_weeklyGoal > 0) _buildGoalCard(logs),
            _buildActivityChart(logs),
            const SizedBox(height: 12),
            _buildCalendar(logsByDay),
            if (selectedDay == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
                child: Text(t('calendar_hint'), style: inter(13, color: _p.muted)),
              )
            else ...[
              _buildDayHeader(
                selectedDay,
                dayLogs,
                action: TextButton(
                  onPressed: () {
                    setState(() => _selectedDay = null);
                    _openTab(_historyTab);
                  },
                  child: Text(t('show_all')),
                ),
              ),
              if (dayLogs.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(t('no_logs_day'), style: inter(14, color: _p.muted)),
                ),
              for (final log in dayLogs) _buildLogTile(log),
            ],
          ],
        ),
      ),
    ]);
  }

  Widget _buildActivityChart(List<Map<String, dynamic>> logs) {
    final trend = buildTrend(logs, _trendRange, DateTime.now());
    final average = trend.totals.reduce((a, b) => a + b) / trend.totals.length;
    final bar = _selectedBar;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _p.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('trend_${_trendRange.name}'), style: inter(16, weight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            bar == null
                ? '${t('average')}: ${average.round()} ${t('mins')}'
                : '${_barTitle(trend.starts[bar])}: ${trend.totals[bar]} ${t('mins')} • ${t('sessions')}: ${trend.counts[bar]}',
            style: inter(13, weight: FontWeight.w500, color: bar == null ? _p.muted : _p.accent),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<TrendRange>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                for (final range in TrendRange.values)
                  ButtonSegment(value: range, label: Text(t('range_${range.name}'))),
              ],
              selected: {_trendRange},
              onSelectionChanged: (selection) {
                setState(() {
                  _trendRange = selection.first;
                  _selectedBar = null;
                });
                _chartController.forward(from: 0);
              },
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 170,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  final count = trend.totals.length;
                  final tapped = (details.localPosition.dx / constraints.maxWidth * count).floor().clamp(0, count - 1);
                  setState(() => _selectedBar = tapped == _selectedBar ? null : tapped);
                },
                child: Semantics(
                  label: [for (final (i, label) in trend.labels.indexed) '$label ${trend.totals[i]}'].join(', '),
                  child: AnimatedBuilder(
                    animation: _chartAnimation,
                    builder: (context, child) => CustomPaint(
                      painter: BarChartPainter(
                        trend.totals,
                        trend.labels,
                        palette: _p,
                        average: average,
                        selected: _selectedBar,
                        animationValue: _chartAnimation.value,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _barTitle(DateTime start) => switch (_trendRange) {
        TrendRange.week => DateFormat.MMMEd().format(start),
        TrendRange.month =>
          '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM').format(DateTime(start.year, start.month, start.day + 6))}',
        TrendRange.year => DateFormat.yMMMM().format(start),
      };

  /// Calendar shading: 0 = nothing logged, 1 = rest or under 30 minutes,
  /// 2 = under an hour, 3 = an hour or more.
  Color _heatColor(int level) => switch (level) {
        0 => Colors.transparent,
        1 => Color.alphaBlend(_p.accent.withAlpha(45), _p.card),
        2 => Color.alphaBlend(_p.accent.withAlpha(110), _p.card),
        _ => _p.accent,
      };

  int _heatLevel(List<Map<String, dynamic>>? logs) {
    if (logs == null) return 0;
    final minutes = logs.fold(0, (sum, log) => sum + logMinutes(log));
    return minutes >= 60 ? 3 : minutes >= 30 ? 2 : 1;
  }

  Widget _buildCalendar(Map<String, List<Map<String, dynamic>>> logsByDay) {
    final now = DateTime.now();
    return Container(
      decoration: _p.cardDecoration,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TableCalendar<Map<String, dynamic>>(
            locale: isTurkish.value ? 'tr' : 'en',
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: now, // Future days can't be selected
            focusedDay: _focusedDay,
            startingDayOfWeek: StartingDayOfWeek.monday, // Matches weekly streak and goal
            availableGestures: AvailableGestures.horizontalSwipe, // Vertical swipes scroll the page
            daysOfWeekHeight: 24,
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: inter(12, color: _p.muted),
              weekendStyle: inter(12, color: _p.muted),
            ),
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                // Tapping the selected day again clears the selection.
                _selectedDay = isSameDay(_selectedDay, selectedDay) ? null : selectedDay;
                _focusedDay = focusedDay;
              });
            },
            onPageChanged: (focusedDay) => _focusedDay = focusedDay,
            calendarFormat: _calendarFormat,
            availableCalendarFormats: {
              CalendarFormat.month: t('format_month'),
              CalendarFormat.twoWeeks: t('format_two_weeks'),
              CalendarFormat.week: t('format_week'),
            },
            onFormatChanged: (format) => setState(() => _calendarFormat = format),
            headerStyle: HeaderStyle(
              titleCentered: true,
              titleTextStyle: inter(15, weight: FontWeight.w600),
              formatButtonTextStyle: inter(13, weight: FontWeight.w500),
              formatButtonDecoration: BoxDecoration(
                border: Border.all(color: _p.line),
                borderRadius: BorderRadius.circular(12),
              ),
              leftChevronIcon: Icon(Icons.chevron_left, color: _p.muted),
              rightChevronIcon: Icon(Icons.chevron_right, color: _p.muted),
            ),
            eventLoader: (day) => logsByDay[dayKey(day)] ?? [],
            calendarBuilders: CalendarBuilders(
              prioritizedBuilder: (context, day, focusedDay) {
                final level = _heatLevel(logsByDay[dayKey(day)]);
                final isToday = isSameDay(day, now);
                final isFuture = dayKey(day).compareTo(dayKey(now)) > 0;
                final isOutside = _calendarFormat == CalendarFormat.month && day.month != focusedDay.month;
                return Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: 36,
                    height: 36,
                    margin: const EdgeInsets.only(top: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _heatColor(level),
                      borderRadius: BorderRadius.circular(11),
                      border: isSameDay(_selectedDay, day)
                          ? Border.all(color: _p.ink, width: 2)
                          : isToday
                              ? Border.all(color: _p.accent, width: 1.5)
                              : null,
                    ),
                    child: Text(
                      '${day.day}',
                      style: inter(
                        14,
                        weight: isToday ? FontWeight.w700 : FontWeight.w500,
                        color: level == 3
                            ? _p.onAccent
                            : isFuture || (isOutside && level == 0)
                                ? _p.muted.withAlpha(130)
                                : _p.ink,
                      ),
                    ),
                  ),
                );
              },
              markerBuilder: (context, day, events) {
                if (events.isEmpty) return null;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final log in events.take(4))
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: _getActivityColor(log['type'].toString()), shape: BoxShape.circle),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(t('less'), style: inter(12, color: _p.muted)),
              const SizedBox(width: 4),
              for (var level = 0; level < 4; level++)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: level == 0 ? _p.field : _heatColor(level),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const SizedBox(width: 4),
              Text(t('more'), style: inter(12, color: _p.muted)),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------
  // 🗂️ HISTORY
  // ---------------------------------------------------------
  Widget _buildHistoryTab(Map<String, List<Map<String, dynamic>>> logsByDay) {
    final days = logsByDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return _tabView([
      SliverToBoxAdapter(child: _buildHeader(t('tab_history'))),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(t(days.isEmpty ? 'no_logs' : 'swipe_hint'), style: inter(13, color: _p.muted)),
        ),
      ),
      SliverList.builder(
        itemCount: days.length,
        itemBuilder: (context, index) {
          final dayLogs = logsByDay[days[index]]!;
          return Column(
            key: ValueKey(days[index]),
            children: [
              _buildDayHeader(logDay(dayLogs.first), dayLogs),
              for (final log in dayLogs) _buildLogTile(log),
            ],
          );
        },
      ),
    ]);
  }

  String _dayTitle(DateTime day) {
    final now = DateTime.now();
    if (isSameDay(day, now)) return t('today');
    if (isSameDay(day, DateTime(now.year, now.month, now.day - 1))) return t('yesterday');
    return (day.year == now.year ? DateFormat.MMMEd() : DateFormat.yMMMEd()).format(day);
  }

  Widget _buildDayHeader(DateTime day, List<Map<String, dynamic>> logs, {Widget? action}) {
    final minutes = logs.fold(0, (sum, log) => sum + logMinutes(log));
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(_dayTitle(day), style: inter(16, weight: FontWeight.w700))),
          if (minutes > 0) Text('$minutes ${t('mins')}', style: inter(13, weight: FontWeight.w600, color: _p.muted)),
          ?action,
        ],
      ),
    );
  }

  Widget _buildLogTile(Map<String, dynamic> log) {
    final type = log['type'].toString();
    final color = _getActivityColor(type);
    final minutes = logMinutes(log);
    final notes = (log['notes'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(log['id']),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => _deleteWithUndo(log),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(color: _p.danger, borderRadius: BorderRadius.circular(16)),
          child: Icon(Icons.delete_outline, color: _p.card),
        ),
        child: Material(
          color: _p.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: _p.line)),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: () => _showEditSheet(log),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withAlpha(35), borderRadius: BorderRadius.circular(12)),
              child: Icon(_getActivityIcon(type), color: color, size: 22),
            ),
            title: Text(type, style: inter(15, weight: FontWeight.w600)),
            subtitle: notes.isEmpty
                ? null
                : Text(notes, style: inter(13, color: _p.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: minutes > 0 ? Text('$minutes ${t('min')}', style: inter(14, weight: FontWeight.w600)) : null,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // ⏳ LOADING
  // ---------------------------------------------------------
  Widget _buildLoadingScreen() {
    if (_loadFailed) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off, size: 40, color: _p.muted),
                const SizedBox(height: 16),
                Text(t('error_load'), textAlign: TextAlign.center, style: inter(15)),
                const SizedBox(height: 16),
                FilledButton(onPressed: _retryNow, child: Text(t('retry'))),
              ],
            ),
          ),
        ),
      );
    }
    return const Scaffold(body: SafeArea(child: DashboardSkeleton()));
  }

  // ---------------------------------------------------------
  // ⚙️ SETTINGS
  // ---------------------------------------------------------
  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Localizations.localeOf(sheetContext); // Rebuild when the language changes.
          final p = Palette.of(sheetContext);
          Widget label(String text) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(text, style: inter(13, weight: FontWeight.w600, color: p.muted)),
              );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('settings'), style: inter(22, weight: FontWeight.w700, color: p.ink)),
                const SizedBox(height: 20),
                label(t('language')),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('English')),
                    ButtonSegment(value: true, label: Text('Türkçe')),
                  ],
                  selected: {isTurkish.value},
                  onSelectionChanged: (selection) => _setLanguage(selection.first),
                ),
                const SizedBox(height: 20),
                label(t('theme')),
                SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: [
                    for (final mode in ThemeMode.values)
                      ButtonSegment(value: mode, label: Text(t('theme_${mode.name}'))),
                  ],
                  selected: {appThemeMode.value},
                  onSelectionChanged: (selection) {
                    _setThemeMode(selection.first);
                    setSheetState(() {});
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(t('goal_title'), style: inter(15, weight: FontWeight.w500, color: p.ink)),
                  trailing: Text(
                    _weeklyGoal > 0 ? '$_weeklyGoal ${t('mins')}' : t('goal_set'),
                    style: inter(14, weight: FontWeight.w600, color: p.accent),
                  ),
                  onTap: () async {
                    await _editGoal();
                    if (sheetContext.mounted) setSheetState(() {});
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout, color: p.danger),
                  title: Text(t('sign_out'), style: inter(15, weight: FontWeight.w500, color: p.danger)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _signOut();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------
  // 📝 EDIT LOG SHEET
  // ---------------------------------------------------------

  void _showEditSheet(Map<String, dynamic> log) {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final entry = _Entry(log['type'].toString(), minutes: logMinutes(log), notes: (log['notes'] ?? '').toString());
    DateTime selectedDate = logDay(log);
    bool saving = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final p = Palette.of(context);

          Future<void> save() async {
            if (saving) return;
            setModalState(() => saving = true);
            try {
              await Supabase.instance.client.from('activity_logs').update({
                'activity_date': dayKey(selectedDate),
                'type': entry.type,
                'duration': entry.minutes,
                'notes': entry.notes,
              }).match({'id': log['id']});
              HapticFeedback.lightImpact();
              if (context.mounted) Navigator.pop(context);
            } catch (e) {
              if (!context.mounted) return;
              setModalState(() => saving = false);
              _showInfoDialog(t('error_title'), t('error_save'));
            }
          }

          Future<void> pickDate() async {
            final picked = await _pickDay(selectedDate);
            if (picked != null && context.mounted) setModalState(() => selectedDate = picked);
          }

          final isOtherDate = !isSameDay(selectedDate, now) && !isSameDay(selectedDate, yesterday);

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.9,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (context, scrollController) => Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: Column(
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(color: p.line, borderRadius: BorderRadius.circular(2)),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                      children: [
                        Text(t('edit_log'), style: inter(22, weight: FontWeight.w700, color: p.ink)),
                        const SizedBox(height: 20),

                        // DATE
                        _sheetLabel(t('date_label')),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(t('today')),
                              selected: isSameDay(selectedDate, now),
                              onSelected: (_) => setModalState(() => selectedDate = now),
                            ),
                            ChoiceChip(
                              label: Text(t('yesterday')),
                              selected: isSameDay(selectedDate, yesterday),
                              onSelected: (_) => setModalState(() => selectedDate = yesterday),
                            ),
                            ChoiceChip(
                              avatar: Icon(Icons.calendar_today, size: 16, color: p.muted),
                              label: Text(isOtherDate ? DateFormat.yMMMd().format(selectedDate) : t('pick_date')),
                              selected: isOtherDate,
                              onSelected: (_) => pickDate(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // ACTIVITY
                        _sheetLabel(t('activity_label')),
                        _buildTagGrid(
                          p,
                          tags: {..._activityTags, log['type'].toString()},
                          chosen: {entry.type},
                          onTap: (tag) => setModalState(() => entry.type = tag),
                        ),
                        const SizedBox(height: 16),
                        _buildEntryCard(p, entry, update: setModalState),
                          TextButton.icon(
                            onPressed: saving
                                ? null
                                : () {
                                    Navigator.pop(context);
                                    _deleteWithUndo(log);
                                  },
                            style: TextButton.styleFrom(
                              foregroundColor: p.danger,
                              minimumSize: const Size(double.infinity, 48),
                            ),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(t('delete')),
                          ),
                      ],
                    ),
                  ),

                  // SAVE (always in reach)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(24, 12, 24, 12 + MediaQuery.paddingOf(context).bottom),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
                    child: FilledButton(
                      onPressed: !saving && entry.isComplete ? save : null,
                      child: saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(t('update')),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(_reloadIfNotLive);
  }

  Widget _buildTagGrid(
    Palette p, {
    required Set<String> tags,
    required Set<String> chosen,
    required void Function(String) onTap,
    void Function(String)? onLongPress,
    VoidCallback? onAdd,
    bool deleting = false,
  }) {
    return GridView(
      shrinkWrap: true,
      primary: false,
      padding: const EdgeInsets.only(top: 4),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 110,
        mainAxisExtent: 80,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      children: [
        for (final tag in tags)
          _buildTagTile(
            p,
            key: ValueKey('tag-$tag'),
            label: tag,
            icon: _getActivityIcon(tag),
            color: _getActivityColor(tag),
            selected: !deleting && chosen.contains(tag),
            deleting: deleting,
            onTap: () => onTap(tag),
            onLongPress: onLongPress == null ? null : () => onLongPress(tag),
          ),
        if (onAdd != null) _buildTagTile(p, label: t('add'), icon: Icons.add, color: p.accent, onTap: onAdd),
      ],
    );
  }

  /// Duration and notes of one activity.
  Widget _buildEntryCard(
    Palette p,
    _Entry entry, {
    required void Function(VoidCallback) update,
    VoidCallback? onRemove,
  }) {
    const presets = [30, 45, 60, 90];
    return Container(
      key: ObjectKey(entry),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: p.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Icon(_getActivityIcon(entry.type), size: 22, color: _getActivityColor(entry.type)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.type,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: inter(15, weight: FontWeight.w600, color: p.ink),
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: t('delete'),
                    onPressed: onRemove,
                    icon: Icon(Icons.close, size: 20, color: p.muted),
                  ),
              ],
            ),
          ),
          if (isRestActivity(entry.type))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(t('tip_shield'), style: inter(13, color: p.accent)),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: t('minus_5'),
                onPressed: entry.minutes > 0 ? () => update(() => entry.setMinutes(entry.minutes - 5)) : null,
                icon: const Icon(Icons.remove),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: entry.minutesText,
                  textAlign: TextAlign.center,
                  style: inter(18, weight: FontWeight.w700, color: p.ink),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: InputDecoration(hintText: t('custom_min')),
                  onChanged: (value) => update(() => entry.minutes = int.tryParse(value) ?? 0),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: t('plus_5'),
                onPressed: () => update(() => entry.setMinutes(entry.minutes + 5)),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [
              for (final minutes in presets)
                ChoiceChip(
                  label: Text('$minutes ${t('min')}'),
                  labelPadding: EdgeInsets.zero, // Fits one row
                  selected: entry.minutes == minutes,
                  onSelected: (selected) => update(() => entry.setMinutes(selected ? minutes : 0)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: entry.notesText,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(hintText: t('notes_hint')),
          ),
        ],
      ),
    );
  }

  Widget _buildTagTile(
    Palette p, {
    Key? key,
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool selected = false,
    bool deleting = false,
  }) {
    return Semantics(
      key: key,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Color.alphaBlend(color.withAlpha(45), p.card) : p.field,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: selected ? BorderSide(color: color, width: 2) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color, size: 26),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: inter(13, weight: selected ? FontWeight.w700 : FontWeight.w500, color: p.ink),
                    ),
                  ],
                ),
              ),
              if (deleting)
                Positioned(top: 6, right: 6, child: Icon(Icons.cancel, size: 18, color: p.danger, semanticLabel: t('delete'))),
            ],
          ),
        ),
      ),
    );
  }

  // --- HELPER METHODS ---
  Widget _sheetLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: inter(15, weight: FontWeight.w600)),
      );

  String _activitySummary(String type, int minutes) => minutes > 0 ? '$type • $minutes ${t('min')}' : type;

  IconData _getActivityIcon(String type) {
    final t = type.toLowerCase();
    if (t.contains('yoga')) { return Icons.self_improvement; }
    if (t.contains('walk')) { return Icons.directions_walk; }
    if (t.contains('run') || t.contains('hiit')) { return Icons.directions_run; }
    if (t.contains('weight') || t.contains('gym') || t.contains('pilates')) { return Icons.fitness_center; }
    if (t.contains('swim')) { return Icons.pool; }
    if (isRestActivity(type)) { return Icons.shield; }
    return Icons.sports_score;
  }

  Color _getActivityColor(String type) {
    final t = type.toLowerCase();
    final (light, dark) = switch (t) {
      _ when t.contains('yoga') => (0xFF7D5BA6, 0xFFBFA3E0),
      _ when t.contains('walk') => (0xFF3B78A8, 0xFF8DBDE3),
      _ when t.contains('run') || t.contains('hiit') => (0xFFB8692A, 0xFFE8AE78),
      _ when t.contains('weight') || t.contains('gym') || t.contains('pilates') => (0xFF4F5FA8, 0xFFA3B0EC),
      _ when t.contains('swim') => (0xFF23838F, 0xFF7CCBD4),
      _ when isRestActivity(type) => (0xFF47835A, 0xFF93CBA3),
      _ => (0xFF6B756F, 0xFFABB6AF),
    };
    return Color(_p.isDark ? dark : light);
  }
} // This closes _DashboardScreenState

/// Pulsing placeholders shaped like the Log tab.
class DashboardSkeleton extends StatefulWidget {
  const DashboardSkeleton({super.key});

  @override
  State<DashboardSkeleton> createState() => _DashboardSkeletonState();
}

class _DashboardSkeletonState extends State<DashboardSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1;
    } else {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Palette.of(context).line;
    Widget block(double height, {double? width}) => Container(
          height: height,
          width: width,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        );
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Align(alignment: Alignment.centerLeft, child: block(44, width: 180)),
              block(122),
              block(108),
              block(256),
            ],
          ),
        ),
      ),
    );
  }
}

class BarChartPainter extends CustomPainter {
  final List<int> values;
  final List<String> labels;
  final Palette palette;
  final double average;
  final int? selected;
  final double animationValue;

  BarChartPainter(
    this.values,
    this.labels, {
    required this.palette,
    required this.average,
    this.selected,
    this.animationValue = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    final maxValue = math.max(1, values.reduce(math.max));
    final spacing = size.width / values.length;
    final barWidth = math.min(32.0, spacing * 0.56);
    final baseline = size.height - 22;
    final maxBarHeight = baseline - 18;

    void drawLabel(String text, double centerX, double y, TextStyle style) {
      textPainter.text = TextSpan(text: text, style: style);
      textPainter.layout();
      textPainter.paint(canvas, Offset(centerX - textPainter.width / 2, y));
    }

    for (int i = 0; i < values.length; i++) {
      // The current period stands out, until another bar is tapped.
      final highlighted = i == (selected ?? values.length - 1);
      final center = (i + 0.5) * spacing;
      // An empty period keeps a stub, so it reads as zero and not as missing.
      final height = math.max(3.0, values[i] / maxValue * maxBarHeight * animationValue);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(center - barWidth / 2, baseline - height, barWidth, height),
          Radius.circular(math.min(8, height / 2)),
        ),
        Paint()..color = highlighted ? palette.accent : Color.alphaBlend(palette.accent.withAlpha(85), palette.card),
      );
      if (values[i] > 0) {
        drawLabel('${values[i]}', center, baseline - height - 16,
            inter(11, weight: FontWeight.w600, color: highlighted ? palette.accent : palette.muted));
      }
      drawLabel(labels[i], center, size.height - 15,
          inter(11, weight: highlighted ? FontWeight.w700 : FontWeight.w500, color: highlighted ? palette.ink : palette.muted));
    }

    if (average > 0) {
      final y = baseline - average / maxValue * maxBarHeight;
      final line = Paint()
        ..color = palette.muted.withAlpha(150)
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), line);
      }
    }
  }

  @override
  bool shouldRepaint(covariant BarChartPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.selected != selected ||
        oldDelegate.palette != palette ||
        !listEquals(oldDelegate.values, values) ||
        !listEquals(oldDelegate.labels, labels);
  }
}

/// A wooden log in outline: a cut end with rings, bark lines and a stub of a
/// branch. Drawn on a 46 x 26 grid.
class _LogPainter extends CustomPainter {
  const _LogPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 46, size.height / 26);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Cut end, with growth rings.
    canvas.drawOval(const Rect.fromLTRB(2, 7, 14, 25), line);
    canvas.drawOval(const Rect.fromLTRB(5.5, 12, 10.5, 20), line);
    // Trunk, open where the branch grows out.
    canvas.drawPath(
      Path()
        ..moveTo(8, 7)
        ..lineTo(23, 7)
        ..lineTo(26, 1.5)
        ..lineTo(31, 3)
        ..lineTo(30, 7)
        ..lineTo(38, 7)
        ..arcToPoint(const Offset(38, 25), radius: const Radius.elliptical(6, 9))
        ..lineTo(8, 25),
      line,
    );
    // Bark.
    canvas.drawLine(const Offset(19, 12.5), const Offset(28, 12.5), line);
    canvas.drawLine(const Offset(33, 12.5), const Offset(37, 12.5), line);
    canvas.drawLine(const Offset(18, 19), const Offset(23, 19), line);
    canvas.drawLine(const Offset(28, 19), const Offset(36, 19), line);
  }

  @override
  bool shouldRepaint(covariant _LogPainter oldDelegate) => oldDelegate.color != color;
}

/// Leaves that fall once when the weekly goal is reached.
class _LeavesPainter extends CustomPainter {
  _LeavesPainter(this.progress, this.colors) : super(repaint: progress);

  final Animation<double> progress;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final time = progress.value;
    if (time == 0 || time == 1) return;
    final random = math.Random(7); // Same leaves on every frame
    for (var i = 0; i < 44; i++) {
      final x = random.nextDouble() * size.width;
      final delay = random.nextDouble() * 0.35;
      final sway = random.nextDouble() * math.pi * 2;
      final leaf = 7 + random.nextDouble() * 7;
      final local = ((time - delay) / 0.65).clamp(0.0, 1.0);
      if (local == 0 || local == 1) continue;
      canvas.save();
      canvas.translate(x + math.sin(local * 6 + sway) * 24, local * (size.height + 40) - 20);
      canvas.rotate(local * 5 + sway);
      final shape = Path()
        ..moveTo(0, -leaf)
        ..quadraticBezierTo(leaf, 0, 0, leaf)
        ..quadraticBezierTo(-leaf, 0, 0, -leaf);
      canvas.drawPath(shape, Paint()..color = colors[i % colors.length].withValues(alpha: math.min(1, (1 - local) * 3)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _LeavesPainter oldDelegate) => !listEquals(oldDelegate.colors, colors);
}
