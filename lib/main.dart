import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'data/app_scope.dart';
import 'data/auth_repository.dart';
import 'data/auth_scope.dart';
import 'data/db/app_database.dart';
import 'data/nutrition_cloud.dart';
import 'data/nutrition_repository.dart';
import 'data/health_remote.dart';
import 'data/health_repository.dart';
import 'data/health_store.dart';
import 'data/prefs_nutrition_store.dart';
import 'data/sqflite_account_store.dart';
import 'data/sqflite_health_store.dart';
import 'data/sqflite_nutrition_store.dart';
import 'data/sqflite_workout_store.dart';
import 'data/step_tracker.dart';
import 'data/synced_health_store.dart';
import 'data/synced_workout_store.dart';
import 'data/workout_remote.dart';
import 'data/workout_repository.dart';
import 'data/workout_store.dart';
import 'screens/main_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/audio_service.dart';
import 'services/firebase_bootstrap.dart';
import 'services/interactive_tour_service.dart';
import 'services/meal_reminder_service.dart';
import 'services/open_food_facts_service.dart';
import 'services/smart_health_cadence_service.dart';
import 'services/step_counter_service.dart';
import 'services/theme_service.dart';
import 'services/workout_reminder_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Khởi tạo Firebase an toàn (tự đọc google-services.json trên máy nếu có;
  // nếu chưa cấu hình thì tự chạy chế độ SQLite offline không báo lỗi).
  await FirebaseBootstrap.init();

  // Mở cơ sở dữ liệu SQLite dùng chung cho toàn nhóm và seed tài khoản mẫu.
  Database? database;
  try {
    database = await AppDatabase.instance.database;
    await SqfliteAccountStore(database).ensureDemoSeeded();
  } catch (e) {
    debugPrint('Không thể mở SQLite, dùng bộ nhớ tạm: $e');
  }

  await AudioService().init();
  await ThemeService.instance.init();
  final prefs = await SharedPreferences.getInstance();
  await SmartHealthCadenceService.instance.init(prefs);
  // Khôi phục cài đặt & đặt lại lịch nhắc ăn/uống, tập luyện theo múi giờ hiện tại.
  MealReminderService().rescheduleAll().catchError((Object _) {});
  await WorkoutReminderService.instance.load();
  WorkoutReminderService.instance.reschedule().catchError((Object _) {});
  // Dinh dưỡng: SQLite chung của nhóm + đồng bộ Firestore; lỗi thì dùng shared_preferences.
  NutritionRepository? nutrition;
  if (database != null) {
    try {
      final store = await SqfliteNutritionStore.open(
        database,
        legacy: prefs,
        cloud: SyncNutritionCloud(),
      );
      LocalBarcodeStore.kv = store;
      nutrition = NutritionRepository(store: store, kv: store);
    } catch (e) {
      debugPrint('Không thể mở kho dinh dưỡng SQLite: $e');
    }
  }
  runApp(HealthFlowApp(prefs: prefs, database: database, nutrition: nutrition));
}

/// Ứng dụng HealthFlow.
///
/// Các repository được tạo một lần ở đây rồi truyền xuống qua [AuthScope] và
/// [AppScope], nên không màn hình nào phải tự khởi tạo lại dữ liệu.
class HealthFlowApp extends StatefulWidget {
  const HealthFlowApp({super.key, this.prefs, this.database, this.nutrition});

  /// Repository dinh dưỡng dựng sẵn (SQLite). Trống thì tự dựng từ [prefs].
  final NutritionRepository? nutrition;

  /// Chỉ dùng để lưu nhật ký dinh dưỡng (module Dinh dưỡng). Để trống thì lưu
  /// trong bộ nhớ tạm (dùng cho kiểm thử).
  final SharedPreferences? prefs;

  /// Cơ sở dữ liệu SQLite dùng chung. Để trống khi chạy widget test không có
  /// plugin nền tảng.
  final Database? database;

  @override
  State<HealthFlowApp> createState() => _HealthFlowAppState();
}

class _HealthFlowAppState extends State<HealthFlowApp>
    with WidgetsBindingObserver {
  late final AuthRepository _auth;
  late final AppData _data;
  bool _wasLoggedIn = false;

  @override
  void initState() {
    super.initState();
    final db = widget.database;
    // Một HealthStore duy nhất dùng chung cho AuthRepository và
    // HealthRepository. Ghi vào SQLite trước (dùng được offline), rồi tự đồng
    // bộ lên Cloud Firestore ở nền khi đã đăng nhập Firebase.
    final HealthStore healthStore = db != null
        ? SyncedHealthStore(
            local: SqfliteHealthStore(db),
            remote: FirestoreHealthRemote(),
          )
        : InMemoryHealthStore();
    final WorkoutStore workoutStore = db != null
        ? SyncedWorkoutStore(
            local: SqfliteWorkoutStore(db),
            remote: FirestoreWorkoutRemote(),
          )
        : InMemoryWorkoutStore();
    _auth = AuthRepository(
      accountStore: db != null ? SqfliteAccountStore(db) : null,
      healthStore: healthStore,
    );
    final prefs = widget.prefs;
    _data = AppData(
      health: HealthRepository(store: healthStore),
      nutrition:
          widget.nutrition ??
          (prefs == null
              ? null
              : NutritionRepository(
                  store: PrefsNutritionStore(prefs),
                  prefs: prefs,
                )),
      workout: WorkoutRepository(store: workoutStore),
      steps: StepTracker(prefs: prefs),
    );
    _auth.addListener(_onAuthChanged);
    WidgetsBinding.instance.addObserver(this);
    _auth.restoreSession();
  }

  /// Quay lại ứng dụng (thường sau khi mất mạng): thử đẩy lại những thay đổi
  /// sức khỏe còn chưa lên cloud.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(SmartHealthCadenceService.instance.recordAppBackgrounded());
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    unawaited(SmartHealthCadenceService.instance.recordAppResumed());
    final user = _auth.currentUser;
    if (user == null) return;
    unawaited(_data.health.retrySync(user.id, heightCm: user.heightCm));
    unawaited(_data.nutrition.syncPending(user.id));
    unawaited(_data.workout.retrySync(user.id));
  }

  void _onAuthChanged() {
    final loggedIn = _auth.isLoggedIn;
    unawaited(
      SmartHealthCadenceService.instance.setUser(_auth.currentUser?.id),
    );
    if (_wasLoggedIn && !loggedIn) {
      _data.clearAll();
      StepCounterService.instance.clear();
      InteractiveTourService.instance.stopForLogout();
    }
    _wasLoggedIn = loggedIn;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.removeListener(_onAuthChanged);
    _auth.dispose();
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      repository: _auth,
      child: AppScope(
        data: _data,
        child: ListenableBuilder(
          listenable: ThemeService.instance,
          builder: (context, _) {
            return MaterialApp(
              title: 'HealthFlow',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: ThemeService.instance.mode,
              home: const AuthGate(),
            );
          },
        ),
      ),
    );
  }
}

/// Cổng vào ứng dụng: chưa đăng nhập thì hiện màn hình chào mừng, đã đăng
/// nhập thì mở thẳng màn hình chính (hoặc onboarding nếu mới đăng ký).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);

    if (auth.isRestoring) {
      return const LeaderThemeScope(
        child: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    if (!auth.isLoggedIn) {
      return const LeaderThemeScope(
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: 250),
          child: WelcomeScreen(key: ValueKey('welcome')),
        ),
      );
    }

    // Nếu người dùng mới đăng nhập lần đầu, hiện onboarding
    if (auth.needsOnboarding) {
      return const LeaderThemeScope(
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: 250),
          child: OnboardingScreen(key: ValueKey('onboarding')),
        ),
      );
    }

    return const AnimatedSwitcher(
      duration: Duration(milliseconds: 250),
      child: MainScreen(key: ValueKey('main')),
    );
  }
}
