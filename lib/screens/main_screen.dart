import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_repository.dart';
import '../data/auth_scope.dart';
import '../services/audio_service.dart';
import '../services/demo_seed_service.dart';
import '../services/interactive_tour_service.dart';
import '../services/step_counter_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/interactive_tour_overlay.dart';
import 'health_screen.dart';
import 'home_screen.dart';
import 'landscape/health_landscape_view.dart';
import 'landscape/nutrition_landscape_view.dart';
import 'landscape/workout_landscape_view.dart';
import 'nutrition_screen.dart';
import 'settings_screen.dart';
import 'workout_screen.dart';

/// Khung chính của ứng dụng sau khi đăng nhập: 5 tab theo bản thiết kế
/// (Trang chủ, Sức khỏe, Tập luyện, Dinh dưỡng, Cài đặt).
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  late PageController _pageController;
  final GlobalKey _pageViewKey = GlobalKey();
  bool? _lastIsLandscape;

  /// Tùy chọn thanh điều hướng khi điện thoại nằm ngang:
  /// - [_isNavOnRight]: đẩy thanh điều hướng sang trái hoặc phải màn hình.
  /// - [_isNavCollapsed]: thu nhỏ thành nút nổi gọn ở góc màn hình.
  bool _isNavOnRight = false;
  bool _isNavCollapsed = false;
  AuthRepository? _authRef;

  /// Đánh dấu userId đã nạp dữ liệu để đổi tài khoản là nạp lại ngay.
  String? _loadedUserId;
  bool _authListenerAttached = false;

  /// Các GlobalKey cho 5 nút điều hướng (tách riêng dọc/ngang tránh trùng key khi xoay máy).
  final List<GlobalKey> _portraitTabKeys =
      List.generate(5, (_) => GlobalKey());
  final List<GlobalKey> _landscapeTabKeys =
      List.generate(5, (_) => GlobalKey());

  late final List<Widget> _portraitScreens = [
    LeaderThemeScope(child: HomeScreen(onNavigate: _navigateTo)),
    const HealthScreen(),
    const LeaderThemeScope(child: WorkoutScreen()),
    const NutritionScreen(),
    const LeaderThemeScope(child: SettingsScreen()),
  ];

  late final List<Widget> _landscapeScreens = [
    LeaderThemeScope(child: HomeScreen(onNavigate: _navigateTo)),
    const HealthLandscapeView(),
    const LeaderThemeScope(child: WorkoutLandscapeView()),
    const NutritionLandscapeView(),
    const LeaderThemeScope(child: SettingsScreen()),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    InteractiveTourService.instance.addListener(_onTourChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  void _onTourChanged() {
    if (!mounted) return;
    final tour = InteractiveTourService.instance;
    if (tour.isActive) {
      if (_isNavCollapsed) {
        _isNavCollapsed = false;
      }
      final desiredTab = tour.currentStep.tabIndex;
      if (_selectedIndex != desiredTab) {
        _navigateTo(desiredTab, fromTour: true);
        return;
      }
    }
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = AuthScope.of(context, listen: false);
    if (!_authListenerAttached) {
      _authListenerAttached = true;
      _authRef = auth;
      auth.addListener(_onUserProfileChanged);
    }
    final user = auth.currentUser;
    if (user != null && _loadedUserId != null && _loadedUserId != user.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
    }
  }

  void _onUserProfileChanged() {
    if (!mounted) return;
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user == null) return;
    final app = AppScope.of(context);
    app.nutrition.syncWithUserProfile(user).ignore();
  }

  @override
  void dispose() {
    _authRef?.removeListener(_onUserProfileChanged);
    InteractiveTourService.instance.removeListener(_onTourChanged);
    _pageController.dispose();
    super.dispose();
  }

  /// Nạp chỉ số sức khỏe, danh mục món ăn và bài tập của người dùng.
  void _loadData() {
    if (!mounted) return;

    precacheImage(
      const ResizeImage(
        AssetImage('assets/images/exercise/workout_emerald_hero.jpg'),
        width: 960,
      ),
      context,
    ).catchError((Object _) {});
    precacheImage(
      const ResizeImage(
        AssetImage('assets/images/exercise/workout_unified.png'),
        width: 160,
      ),
      context,
    ).catchError((Object _) {});

    final auth = AuthScope.of(context, listen: false);
    final user = auth.currentUser;
    if (user == null || _loadedUserId == user.id) return;

    _loadedUserId = user.id;

    final app = AppScope.of(context);
    final isDemo = user.email.toLowerCase() == 'minhanh@gmail.com' ||
        user.id == 'user-demo';
    app.health
        .load(
          user.id,
          heightCm: user.heightCm,
          seedIfEmpty: isDemo,
        )
        .then((_) {
      if (mounted) {
        StepCounterService.instance.load(user.id, health: app.health);
      }
    });
    // Đếm bước chân thực tế (xin quyền vận động lần đầu, lỗi thì bỏ qua).
    app.steps.start(userId: user.id, health: app.health).ignore();
    app.nutrition.loadCatalog();
    app.workout.loadCatalog();
    app.workout.loadForUser(user.id, seedIfEmpty: isDemo);
    // Máy mới chưa có dữ liệu thì kéo từ Firestore về rồi mới nạp ngày hôm nay.
    app.nutrition.restoreFromCloud(user.id).whenComplete(() {
      if (!mounted) return;
      app.nutrition.loadDay(
        userId: user.id,
        calorieGoal: user.dailyCalorieGoal,
      ).then((_) {
        if (isDemo && mounted) {
          DemoSeedService.ensureRichDemoData(
            user: user,
            appData: app,
            auth: auth,
          ).ignore();
        }
      });
    });

    // Tự động kích hoạt Hướng dẫn tương tác bắt buộc cho tài khoản mới tạo.
    InteractiveTourService.instance.checkAndStartIfMandatory(
      userId: user.id,
      isDemoAccount: isDemo,
    );
  }

  void _navigateTo(int index, {bool fromTour = false}) {
    if (index < 0 || index >= _portraitScreens.length) return;
    if (!fromTour && InteractiveTourService.instance.isActive) {
      final advanced =
          InteractiveTourService.instance.handleTargetTabTapped(index);
      if (advanced) {
        AudioService().playSuccess();
      }
    }
    if (index == _selectedIndex) return;

    if ((index - _selectedIndex).abs() > 1) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(index);
      }
    } else {
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }
    setState(() => _selectedIndex = index);
  }

  void _onPageChanged(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isLandscape = AdaptiveLayout.isLandscape(context);
    final activeScreens = isLandscape ? _landscapeScreens : _portraitScreens;

    // Khi xoay dọc <-> ngang, đảm bảo PageController luôn neo đúng tab đang chọn
    // (không bao giờ bị nhảy ngầm về trang 0 - Trang chủ).
    if (_lastIsLandscape != isLandscape) {
      final wasInitialized = _lastIsLandscape != null;
      _lastIsLandscape = isLandscape;
      if (wasInitialized) {
        if (!_pageController.hasClients) {
          _pageController.dispose();
          _pageController = PageController(initialPage: _selectedIndex);
        } else {
          final targetIndex = _selectedIndex;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_pageController.hasClients) return;
            if (_pageController.page?.round() != targetIndex) {
              _pageController.jumpToPage(targetIndex);
            }
          });
        }
      }
    }

    final tour = InteractiveTourService.instance;
    final pageView = PageView(
      key: _pageViewKey,
      controller: _pageController,
      onPageChanged: _onPageChanged,
      physics: tour.isActive
          ? const NeverScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      children: [
        for (var i = 0; i < activeScreens.length; i++)
          TickerMode(
            enabled: i == _selectedIndex,
            child: RepaintBoundary(child: activeScreens[i]),
          ),
      ],
    );

    final sideNav = LeaderThemeScope(
      child: AdaptiveSideNav(
        selectedIndex: _selectedIndex,
        onItemTapped: _navigateTo,
        isRightSide: _isNavOnRight,
        onToggleSide: () => setState(() => _isNavOnRight = !_isNavOnRight),
        onCollapse: () => setState(() => _isNavCollapsed = true),
        tabKeys: _landscapeTabKeys,
      ),
    );

    final targetTabIdx = tour.isActive ? tour.currentStep.targetTabToTap : null;
    final GlobalKey? activeTargetKey = targetTabIdx == null
        ? null
        : (isLandscape
            ? _landscapeTabKeys[targetTabIdx]
            : _portraitTabKeys[targetTabIdx]);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // Đang chạy hướng dẫn tương tác bắt buộc thì không cho bấm Back thoát ngang.
        if (InteractiveTourService.instance.isActive) return;
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Thoát ứng dụng'),
            content: const Text('Bạn có chắc chắn muốn thoát HealthFlow?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Không'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Có'),
              ),
            ],
          ),
        );
        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      // Dùng chung một cấu trúc cây Scaffold -> Row -> Expanded -> Stack cho cả
      // dọc và ngang để PageView không bao giờ bị hủy & dựng lại về trang 0 khi xoay máy.
      child: Stack(
        fit: StackFit.expand,
        children: [
          Scaffold(
            body: Row(
              children: [
                if (isLandscape && !_isNavOnRight && !_isNavCollapsed) sideNav,
                Expanded(
                  child: Stack(
                    children: [
                      pageView,
                      if (isLandscape && _isNavCollapsed)
                        Align(
                          alignment: _isNavOnRight
                              ? Alignment.topRight
                              : Alignment.topLeft,
                          child: LeaderThemeScope(
                            child: CompactNavButton(
                              selectedIndex: _selectedIndex,
                              onItemTapped: _navigateTo,
                              isRightSide: _isNavOnRight,
                              onExpandRail: () =>
                                  setState(() => _isNavCollapsed = false),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (isLandscape && _isNavOnRight && !_isNavCollapsed) sideNav,
              ],
            ),
            bottomNavigationBar: isLandscape
                ? null
                : LeaderThemeScope(
                    child: AppBottomNav(
                      selectedIndex: _selectedIndex,
                      onItemTapped: _navigateTo,
                      tabKeys: _portraitTabKeys,
                    ),
                  ),
          ),
          if (tour.isActive)
            InteractiveTourOverlay(
              step: tour.currentStep,
              stepIndex: tour.stepIndex,
              totalSteps: tour.totalSteps,
              targetKey: activeTargetKey,
              onSkipStep: () async {
                AudioService().playTap();
                final nextTab =
                    await InteractiveTourService.instance.skipCurrentStep();
                if (nextTab != null && mounted) {
                  _navigateTo(nextTab, fromTour: true);
                }
              },
              onDismissAll: () async {
                AudioService().playTap();
                await InteractiveTourService.instance.completeTour();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Đã tắt hướng dẫn. Bạn có thể xem lại bất cứ lúc nào trong Cài đặt.',
                      ),
                    ),
                  );
              },
              onComplete: () async {
                AudioService().playSuccess();
                await InteractiveTourService.instance.completeTour();
              },
            ),
        ],
      ),
    );
  }
}
