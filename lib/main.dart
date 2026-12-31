import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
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

Future<void> _toggleLanguage() async {
  setTurkish(!isTurkish.value);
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
    'recent': 'Recent Logs',
    'log_btn': 'Log Activity',
    'save': 'Save Entry',
    'activity_label': 'Activity Type',
    'duration_label': 'Duration',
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
    'notes_label': 'Notes',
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
    'streak_desc':
        'Consecutive days, weeks, or months with at least one log, added to your starting total. The current run restarts after a missed day, week, or month.',
    'stacking_desc': 'The total count of days where you performed more than one activity.',
    'delete_tag_title': 'Delete Tag',
    'delete_tag_body': 'Remove this activity tag? Your past logs are kept.',
    'delete_confirm_title': 'Delete Log',
    'delete_confirm_body': 'Remove this activity log?',
    'date_label': 'Date',
    'error_title': 'Something went wrong',
    'error_save': 'Failed to save. Please try again.',
    'error_delete': 'Failed to delete. Please try again.',
    'error_load': 'Could not load your logs. Check your connection.',
    'error_refresh': "Can't refresh right now. Showing saved logs.",
    'error_unexpected': 'An unexpected error occurred.',
    'retry': 'Retry',
    'log_again': 'Log again today',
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
  },
  'tr': {
    'good_morning': 'Log Lady Günaydın,',
    'good_afternoon': 'Log Lady İyi Günler,',
    'good_evening': 'Log Lady İyi Akşamlar,',
    'fitness_hq': 'Logland',
    'stacking': 'Zincirleme',
    'recent': 'Son Kayıtlar',
    'log_btn': 'Aktivite Ekle',
    'save': 'Kaydet',
    'activity_label': 'Aktivite Türü',
    'duration_label': 'Süre',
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
    'notes_label': 'Notlar',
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
    'streak_desc':
        'En az bir kayıt içeren ardışık gün, hafta veya aylar, başlangıç toplamınıza eklenir. Bir gün, hafta veya ay kaçırıldığında güncel seri yeniden başlar.',
    'stacking_desc': 'Birden fazla aktivite yaptığınız toplam gün sayısı.',
    'delete_tag_title': 'Etiketi Sil',
    'delete_tag_body': 'Bu aktivite etiketi kaldırılsın mı? Geçmiş kayıtlarınız korunur.',
    'delete_confirm_title': 'Kaydı Sil',
    'delete_confirm_body': 'Bu aktivite kaydı silinsin mi?',
    'date_label': 'Tarih',
    'error_title': 'Bir sorun oluştu',
    'error_save': 'Kayıt başarısız. Lütfen tekrar deneyin.',
    'error_delete': 'Silme başarısız. Lütfen tekrar deneyin.',
    'error_load': 'Kayıtlar yüklenemedi. Bağlantınızı kontrol edin.',
    'error_refresh': 'Şu anda yenilenemiyor. Kayıtlı veriler gösteriliyor.',
    'error_unexpected': 'Beklenmeyen bir hata oluştu.',
    'retry': 'Tekrar Dene',
    'log_again': 'Bugün tekrar ekle',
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

({int daily, int weekly, int monthly}) currentRuns(Iterable<DateTime> days, DateTime now) {
  return (
    daily: _countRun(
      days.map(dayKey).toSet(),
      DateTime(now.year, now.month, now.day),
      (d) => DateTime(d.year, d.month, d.day - 1),
    ),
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

({List<int> totals, List<String> labels}) buildTrend(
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
  for (final log in logs) {
    minutes.update(dayKey(bucketOf(logDay(log))), (m) => m + logMinutes(log), ifAbsent: () => logMinutes(log));
  }
  return (
    totals: [for (final s in starts) minutes[dayKey(s)] ?? 0],
    labels: [for (final s in starts) label.format(s)],
  );
}

class LogLadyApp extends StatelessWidget {
  const LogLadyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isTurkish,
      builder: (context, turkish, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(turkish ? 'tr' : 'en'),
        supportedLocales: const [Locale('en'), Locale('tr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFF0F2F5),
          textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme),
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2D3436)),
          useMaterial3: true,
        ),
        home: const AuthGate(),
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
    return GestureDetector(
      onTap: _toggleLanguage,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              Localizations.localeOf(context).languageCode.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.language, size: 16),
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                const Align(alignment: Alignment.centerRight, child: LanguageButton()),
                Text(
                  'Logland',
                  style: GoogleFonts.inter(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2D3436),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  t(_isSignIn ? 'welcome_back' : 'create_your_account'),
                  style: GoogleFonts.inter(fontSize: 16, color: Colors.grey[500]),
                ),
                const SizedBox(height: 40),

                // Form Card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 20, offset: const Offset(0, 8)),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Email
                      Text(t('email'), style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[600])),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: InputDecoration(
                          hintText: 'you@example.com',
                          filled: true,
                          fillColor: const Color(0xFFF0F2F5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Password
                      Text(t('password'), style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[600])),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          hintText: '••••••••',
                          filled: true,
                          fillColor: const Color(0xFFF0F2F5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        ),
                      ),

                      // Error message
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: GoogleFonts.inter(color: Colors.red.shade700, fontSize: 13),
                          ),
                        ),
                      ],

                      if (_infoMessage != null) ...[
                        const SizedBox(height: 16),
                        Text(_infoMessage!, style: GoogleFonts.inter(color: Colors.green.shade800, fontSize: 13)),
                      ],

                      if (_isSignIn)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _isLoading ? null : _sendResetLink,
                            child: Text(t('forgot_password')),
                          ),
                        ),

                      const SizedBox(height: 28),

                      // Primary button
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2D3436),
                            disabledBackgroundColor: Colors.grey.shade300,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Text(
                                  t(_isSignIn ? 'sign_in' : 'create_account'),
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Toggle link
                Center(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _isSignIn = !_isSignIn;
                      _errorMessage = null;
                      _infoMessage = null;
                    }),
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 14),
                        children: [
                          TextSpan(text: t(_isSignIn ? 'no_account' : 'have_account')),
                          TextSpan(
                            text: t(_isSignIn ? 'create_account' : 'sign_in'),
                            style: GoogleFonts.inter(
                              color: const Color(0xFF2D3436),
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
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
                Text(t('new_password_title'), style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 24),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: InputDecoration(labelText: t('new_password'), errorText: _errorMessage, filled: true, fillColor: Colors.white),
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

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with SingleTickerProviderStateMixin {
  // ---------------------------------------------------------
  // 🎛️ CONFIGURATION: LEGACY STARTING POINTS
  // ---------------------------------------------------------
  static const int legacyStreakDays = 5000; // Added to every streak total
  static const int legacyStackCount = 50; // Double-session days before the app

  // ---------------------------------------------------------
  // 📊 STATE VARIABLES
  // ---------------------------------------------------------
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  CalendarFormat _calendarFormat = CalendarFormat.twoWeeks;
  TrendRange _trendRange = TrendRange.week;
  int _weeklyGoal = 0; // Minutes; 0 means no goal set
  bool _quickLogging = false;

  // Default Tags
  List<String> _activityTags = ['Yoga', 'HIIT', 'Walk', 'Run', 'Pilates', 'Weights', 'Swim', 'Rest'];
  // Deleted tags that past logs still use, so they aren't offered again.
  Set<String> _hiddenTags = {};

  late final String _userId = Supabase.instance.client.auth.currentUser!.id;
  String get _cacheKey => 'logs_cache_$_userId';

  List<Map<String, dynamic>>? _logs; // null until loaded from the cache or server
  StreamSubscription<List<Map<String, dynamic>>>? _logSubscription;
  Timer? _retryTimer;
  int _retryCount = 0;
  bool _loadFailed = false;
  bool _realtimeFailed = false;
  int _lastLogCount = -1;
  final Set<dynamic> _deletedIds = {};

  late AnimationController _chartController;
  late Animation<double> _chartAnimation;

  @override
  void initState() {
    super.initState();
    _chartController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _chartAnimation = CurvedAnimation(parent: _chartController, curve: Curves.easeOutQuart);
    _chartController.forward();
    _loadSaved();
    _subscribeToLogs();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _logSubscription?.cancel();
    _chartController.dispose();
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
          },
          // Live updates failed. Supabase rejoins by itself, and a failed load
          // also closes the stream, which is handled in onDone.
          onError: (Object _) => _realtimeFailed = true,
          onDone: _scheduleRetry,
        );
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

  /// Adds today's log in one tap, with an undo in case the tap was a mistake.
  Future<void> _quickLog(String type, int duration) async {
    if (_quickLogging) return;
    setState(() => _quickLogging = true);
    final table = Supabase.instance.client.from('activity_logs');
    try {
      final saved = await table.insert({
        'activity_date': dayKey(DateTime.now()),
        'type': type,
        'duration': duration,
        'user_id': _userId,
      }).select('id').single();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('${t('logged')}: ${_activitySummary(type, duration)}'),
          duration: const Duration(seconds: 5),
          persist: false,
          action: SnackBarAction(label: t('undo'), onPressed: () => _deleteLog(saved['id'])),
        ));
      _reloadIfNotLive();
    } catch (e) {
      if (mounted) _showInfoDialog(t('error_title'), t('error_save'));
    } finally {
      if (mounted) setState(() => _quickLogging = false);
    }
  }

  Future<bool> _deleteLog(dynamic id) async {
    try {
      await Supabase.instance.client.from('activity_logs').delete().match({'id': id});
      if (mounted) setState(() => _deletedIds.add(id));
      return true;
    } catch (e) {
      if (mounted) _showInfoDialog(t('error_title'), t('error_delete'));
      return false;
    }
  }

  Future<bool> _confirmAndDelete(dynamic id) async {
    final confirmed = await _confirm(t('delete_confirm_title'), t('delete_confirm_body'), t('delete'));
    return confirmed && await _deleteLog(id);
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
            child: Text(action, style: const TextStyle(color: Colors.red)),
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
        title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('weekly_goal', _weeklyGoal);
  }

  Future<void> _addTag() async {
    final tag = await _askForText(title: t('add_tag_title'), hint: t('enter_tag'), action: t('add'));
    if (tag == null || tag.isEmpty || !mounted) return;
    setState(() {
      _hiddenTags.remove(tag);
      if (!_activityTags.contains(tag)) _activityTags = [..._activityTags, tag];
    });
    await _saveTags();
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
  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // Rebuild when the language changes.
    final loadedLogs = _logs;
    if (loadedLogs == null) return _buildLoadingScreen();

    final logs = loadedLogs.where((e) => !_deletedIds.contains(e['id'])).toList();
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
    final selectedDay = _selectedDay;
    final visibleLogs = selectedDay == null ? logs : logsByDay[dayKey(selectedDay)] ?? [];
    final runs = currentRuns(logs.map(logDay), DateTime.now());
    final stacks = legacyStackCount + logsByDay.values.where((day) => day.length > 1).length;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            if (_loadFailed) SliverToBoxAdapter(child: _buildRefreshFailedBanner()),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (logs.isNotEmpty) _buildQuickLog(logs),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStreakCard(t('daily'), Icons.local_fire_department, Colors.orange,
                            legacyStreakDays, runs.daily, t('days')),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStreakCard(t('weekly'), Icons.calendar_view_week, Colors.deepOrange,
                            legacyStreakDays ~/ 7, runs.weekly, t('weeks')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStreakCard(t('monthly'), Icons.calendar_month, Colors.red,
                            legacyStreakDays ~/ 30, runs.monthly, t('months')),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildSmartCard(
                          title: t('stacking'),
                          icon: Icons.layers,
                          iconColor: Colors.pinkAccent,
                          description: t('stacking_desc'),
                          value: '$stacks',
                          caption: t('double_sessions'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildGoalCard(logs),
                  const SizedBox(height: 12),
                  _buildActivityChart(logs),
                  const SizedBox(height: 12),
                  _buildCalendar(logsByDay),
                  const SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          selectedDay == null ? t('recent') : DateFormat.yMMMMd().format(selectedDay),
                          style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                      if (selectedDay != null)
                        TextButton(
                          onPressed: () => setState(() => _selectedDay = null),
                          child: Text(t('show_all')),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (visibleLogs.isEmpty)
                    Text(
                      t(selectedDay == null ? 'no_logs' : 'no_logs_day'),
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                ]),
              ),
            ),
            SliverPadding(
              // Bottom space keeps the last log clear of the floating button.
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 100),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => _buildLogTile(visibleLogs[index]),
                  childCount: visibleLogs.length,
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: FloatingActionButton.extended(
            onPressed: () => _showLogSheet(historicalTags: logs.map((e) => e['type'].toString()).toSet()),
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            elevation: 0,
            label: Text(
              t('log_btn'),
              style: const TextStyle(color: Color(0xFF2D3436), fontWeight: FontWeight.bold, fontSize: 16),
            ),
            icon: const Icon(Icons.add, color: Color(0xFF2D3436)),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  // ---------------------------------------------------------
  // 🎨 UI BUILDERS
  // ---------------------------------------------------------
  Widget _buildLoadingScreen() {
    return Scaffold(
      body: Center(
        child: !_loadFailed
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.cloud_off, size: 40, color: Colors.grey[500]),
                    const SizedBox(height: 16),
                    Text(t('error_load'), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _retryNow, child: Text(t('retry'))),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildRefreshFailedBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 18),
          const SizedBox(width: 12),
          Expanded(child: Text(t('error_refresh'), style: const TextStyle(fontSize: 13))),
          TextButton(onPressed: _retryNow, child: Text(t('retry'))),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final hour = DateTime.now().hour;
    final greeting = hour >= 5 && hour < 12
        ? 'good_morning'
        : hour >= 12 && hour < 18
            ? 'good_afternoon'
            : 'good_evening';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t(greeting), style: GoogleFonts.inter(color: Colors.grey[500], fontSize: 14)),
                Text(t('fitness_hq'), style: GoogleFonts.inter(color: const Color(0xFF2D3436), fontWeight: FontWeight.w800, fontSize: 28)),
              ],
            ),
          ),
          const LanguageButton(),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _signOut,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Icon(Icons.logout, size: 16, color: const Color(0xFF2D3436), semanticLabel: t('sign_out')),
            ),
          ),
        ],
      ),
    );
  }

  /// One-tap repeats of the most recent distinct activities.
  Widget _buildQuickLog(List<Map<String, dynamic>> logs) {
    final recent = logs.map((log) => (log['type'].toString(), logMinutes(log))).toSet().take(4);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('log_again'), style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey[600])),
          const SizedBox(height: 8),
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
                      backgroundColor: Colors.white,
                      onPressed: _quickLogging ? null : () => _quickLog(type, duration),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStreakCard(String title, IconData icon, Color color, int legacy, int run, String unit) {
    return _buildSmartCard(
      title: title,
      icon: icon,
      iconColor: color,
      description: t('streak_desc'),
      value: '${legacy + run} $unit',
      caption: '${t('current_run')}: $run',
    );
  }

  Widget _buildSmartCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required String description,
    required String value,
    required String caption,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey[600]),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.info_outline, size: 14, color: Colors.grey),
                onPressed: () => _showInfoDialog(title, description),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.bold)),
          ),
          Text(caption, style: GoogleFonts.inter(fontSize: 12, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildGoalCard(List<Map<String, dynamic>> logs) {
    final weekStart = startOfWeek(DateTime.now());
    final minutes = logs.where((log) => !logDay(log).isBefore(weekStart)).fold(0, (sum, log) => sum + logMinutes(log));
    final reached = _weeklyGoal > 0 && minutes >= _weeklyGoal;
    return GestureDetector(
      onTap: _editGoal,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flag, size: 18, color: Colors.green),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(t('goal_title'), style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey[600])),
                ),
                Text(
                  _weeklyGoal > 0 ? '$minutes / $_weeklyGoal ${t('mins')}' : t('goal_set'),
                  style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.edit, size: 14, color: Colors.grey),
              ],
            ),
            if (_weeklyGoal > 0) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: math.min(1, minutes / _weeklyGoal),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                color: Colors.green,
                backgroundColor: const Color(0xFFF0F2F5),
              ),
            ],
            if (reached) ...[
              const SizedBox(height: 8),
              Text(t('goal_done'), style: GoogleFonts.inter(fontSize: 12, color: Colors.green.shade800)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActivityChart(List<Map<String, dynamic>> logs) {
    final trend = buildTrend(logs, _trendRange, DateTime.now());
    return Container(
      height: 270,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('trend_${_trendRange.name}'), style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.grey[800])),
          const SizedBox(height: 12),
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
                setState(() => _trendRange = selection.first);
                _chartController.forward(from: 0);
              },
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: AnimatedBuilder(
              animation: _chartAnimation,
              builder: (context, child) => CustomPaint(
                painter: BarChartPainter(trend.totals, trend.labels, animationValue: _chartAnimation.value),
                size: Size.infinite,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(Map<String, List<Map<String, dynamic>>> logsByDay) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      padding: const EdgeInsets.all(12),
      child: TableCalendar<Map<String, dynamic>>(
        locale: isTurkish.value ? 'tr' : 'en',
        firstDay: DateTime.utc(2020, 1, 1),
        lastDay: DateTime.now(), // Future days can't be selected
        focusedDay: _focusedDay,
        startingDayOfWeek: StartingDayOfWeek.monday, // Matches weekly streak and goal
        selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
        onDaySelected: (selectedDay, focusedDay) {
          setState(() {
            // Tapping the selected day again shows all logs.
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
        calendarStyle: const CalendarStyle(
          todayDecoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle),
          selectedDecoration: BoxDecoration(color: Colors.blueAccent, shape: BoxShape.circle),
        ),
        calendarBuilders: CalendarBuilders(
          markerBuilder: (context, day, events) {
            if (events.isEmpty) return null;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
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
        eventLoader: (day) => logsByDay[dayKey(day)] ?? [],
        headerStyle: const HeaderStyle(formatButtonVisible: true, titleCentered: true),
      ),
    );
  }

  Widget _buildLogTile(Map<String, dynamic> log) {
    final type = log['type'].toString();
    final color = _getActivityColor(type);
    final minutes = logMinutes(log);
    final notes = (log['notes'] ?? '').toString();
    final date = DateFormat.MMMd().format(logDay(log));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: ListTile(
        onTap: () => _showLogSheet(log: log),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(12)),
          child: Icon(_getActivityIcon(type), color: color, size: 22),
        ),
        title: Text(type, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(minutes > 0 ? '$date • $minutes ${t('mins')}' : date),
            if (notes.isNotEmpty)
              Text(notes, style: TextStyle(color: Colors.grey[500], fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        trailing: IconButton(
          tooltip: t('delete'),
          icon: Icon(Icons.delete_outline, color: Colors.grey[400]),
          onPressed: () => _confirmAndDelete(log['id']),
        ),
      ),
    );
  }

  // ---------------------------------------------------------
  // 📝 ADD / EDIT LOG SHEET
  // ---------------------------------------------------------

  /// Adds a new log, or edits [log] when given.
  void _showLogSheet({Map<String, dynamic>? log, Set<String> historicalTags = const {}}) {
    const presets = [30, 45, 60, 90];
    final originalDate = log == null ? null : logDay(log);

    String selectedTag = log?['type'].toString() ?? '';
    int selectedDuration = log == null ? 0 : logMinutes(log);
    DateTime selectedDate = originalDate ?? _selectedDay ?? DateTime.now();
    bool saving = false;
    final customDurationCtrl = TextEditingController(
      text: selectedDuration == 0 || presets.contains(selectedDuration) ? '' : '$selectedDuration',
    );
    final notesCtrl = TextEditingController(text: (log?['notes'] ?? '').toString());

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final displayTags = {
            ..._activityTags,
            ...historicalTags.difference(_hiddenTags),
            if (log != null) log['type'].toString(),
          };
          final canSave = !saving && selectedTag.isNotEmpty && (selectedDuration > 0 || isRestActivity(selectedTag));

          Future<void> save() async {
            if (saving) return;
            setModalState(() => saving = true);
            final notes = notesCtrl.text.trim();
            final values = {
              'activity_date': dayKey(selectedDate),
              'type': selectedTag,
              'duration': selectedDuration,
              'notes': notes.isEmpty ? null : notes,
            };
            final table = Supabase.instance.client.from('activity_logs');
            try {
              if (log == null) {
                await table.insert({...values, 'user_id': _userId});
              } else {
                await table.update(values).match({'id': log['id']});
              }
              if (context.mounted) Navigator.pop(context);
            } catch (e) {
              if (!context.mounted) return;
              setModalState(() => saving = false);
              _showInfoDialog(t('error_title'), t('error_save'));
            }
          }

          Widget saveButton(Widget label) => ElevatedButton(
                onPressed: canSave ? save : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2D3436),
                  disabledBackgroundColor: Colors.grey.shade300,
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : label,
              );

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (context, scrollController) => SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 32,
                left: 24,
                right: 24,
                top: 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(10)))),
                  const SizedBox(height: 16),
                  if (log == null)
                    saveButton(const Text('🪵', style: TextStyle(fontSize: 22)))
                  else
                    Text(t('edit_log'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 24),

                  // DATE
                  _sheetLabel(t('date_label')),
                  GestureDetector(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        // Logs already dated in the future must stay editable.
                        lastDate: selectedDate.isAfter(DateTime.now()) ? selectedDate : DateTime.now(),
                      );
                      if (picked != null && context.mounted) setModalState(() => selectedDate = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(color: const Color(0xFFF0F2F5), borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                          const SizedBox(width: 8),
                          Text(DateFormat.yMMMd().format(selectedDate), style: const TextStyle(fontSize: 15)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ACTIVITY TAGS
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _sheetLabel(t('activity_label')),
                      if (log == null)
                        IconButton(
                          tooltip: t('add_tag_title'),
                          icon: const Icon(Icons.add_circle_outline, color: Colors.blue),
                          onPressed: () async {
                            await _addTag();
                            if (context.mounted) setModalState(() {});
                          },
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tag in displayTags)
                        InputChip(
                          label: Text(tag),
                          selected: selectedTag == tag,
                          showCheckmark: false,
                          selectedColor: _getActivityColor(tag),
                          labelStyle: TextStyle(color: selectedTag == tag ? Colors.white : Colors.black),
                          onSelected: (selected) => setModalState(() => selectedTag = selected || log != null ? tag : ''),
                          deleteIcon: const Icon(Icons.close, size: 16),
                          deleteIconColor: selectedTag == tag ? Colors.white70 : Colors.grey,
                          onDeleted: log != null
                              ? null
                              : () async {
                                  if (await _removeTag(tag) && context.mounted) {
                                    setModalState(() {
                                      if (selectedTag == tag) selectedTag = '';
                                    });
                                  }
                                },
                        ),
                    ],
                  ),
                  if (isRestActivity(selectedTag))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(t('tip_shield'), style: TextStyle(color: Colors.green.shade800, fontSize: 12, fontStyle: FontStyle.italic)),
                    ),
                  const SizedBox(height: 24),

                  // DURATION
                  _sheetLabel(t('duration_label')),
                  Wrap(
                    spacing: 12,
                    children: [
                      for (final minutes in presets)
                        ChoiceChip(
                          label: Text('$minutes ${t('min')}'),
                          selected: selectedDuration == minutes,
                          onSelected: (selected) => setModalState(() {
                            selectedDuration = selected ? minutes : 0;
                            customDurationCtrl.clear();
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: customDurationCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _sheetInputDecoration(t('custom_min')),
                    onChanged: (val) => setModalState(() => selectedDuration = int.tryParse(val) ?? 0),
                  ),
                  const SizedBox(height: 24),

                  // NOTES
                  _sheetLabel(t('notes_label')),
                  TextField(controller: notesCtrl, maxLines: 3, decoration: _sheetInputDecoration(t('notes_hint'))),
                  const SizedBox(height: 30),

                  saveButton(Text(
                    t(log == null ? 'save' : 'update'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  )),
                  if (log != null) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: saving
                          ? null
                          : () async {
                              if (await _confirmAndDelete(log['id']) && context.mounted) Navigator.pop(context);
                            },
                      style: TextButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
                      child: Text(t('delete'), style: const TextStyle(color: Colors.red)),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(_reloadIfNotLive);
  }

  // --- HELPER METHODS ---
  static final BoxDecoration _cardDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(24),
    boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 20, offset: const Offset(0, 8))],
  );

  Widget _sheetLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      );

  InputDecoration _sheetInputDecoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFF0F2F5),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
    if (t.contains('yoga')) return Colors.purple;
    if (t.contains('walk')) return Colors.blue;
    if (t.contains('run') || t.contains('hiit')) return Colors.orange;
    if (t.contains('weight') || t.contains('gym') || t.contains('pilates')) return Colors.indigo;
    if (t.contains('swim')) return Colors.cyan;
    if (isRestActivity(type)) return Colors.green;
    return Colors.grey;
  }
} // This closes _DashboardScreenState

class BarChartPainter extends CustomPainter {
  final List<int> values;
  final List<String> labels;
  final double animationValue;

  BarChartPainter(this.values, this.labels, {this.animationValue = 1.0});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final paint = Paint()..color = Colors.red..style = PaintingStyle.fill;
    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);

    int maxVal = values.reduce(math.max);
    if (maxVal == 0) maxVal = 60;

    double barWidth = (size.width / values.length) * 0.4;
    double spacing = size.width / values.length;
    double bottomLabelHeight = 20.0;
    double topValueHeight = 15.0;
    double availableBarHeight = size.height - bottomLabelHeight - topValueHeight;

    for (int i = 0; i < values.length; i++) {
      double barHeight = (values[i] / maxVal) * availableBarHeight * animationValue;
      double x = i * spacing + (spacing - barWidth) / 2;
      double y = size.height - bottomLabelHeight - barHeight;

      RRect rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        const Radius.circular(6),
      );
      canvas.drawRRect(rect, paint);

      // Draw Value (Minutes)
      if (values[i] > 0) {
        textPainter.text = TextSpan(
          text: '${values[i]}',
          style: GoogleFonts.inter(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(x + (barWidth - textPainter.width) / 2, y - 14));
      }

      textPainter.text = TextSpan(
        text: labels[i],
        style: GoogleFonts.inter(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.w500),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(x + (barWidth - textPainter.width) / 2, size.height - 15));
    }
  }

  @override
  bool shouldRepaint(covariant BarChartPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        !listEquals(oldDelegate.values, values) ||
        !listEquals(oldDelegate.labels, labels);
  }
}