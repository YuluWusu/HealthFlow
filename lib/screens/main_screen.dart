import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../services/step_counter_service.dart';
import '../theme/app_theme.dart';
import '../widgets/adaptive_layout.dart';
import '../widgets/app_bottom_nav.dart';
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

  /// Đánh dấu userId đã nạp dữ liệu để đổi tài khoản là nạp lại ngay.
  String? _loadedUserId;

  late final List<Widget> _portraitScreens = [
    LeaderThemeScope(child: HomeScreen(onNavigate: _navigateTo)),
    const HealthScreen(),
    const WorkoutScreen(),
    const NutritionScreen(),
    const LeaderThemeScope(child: SettingsScreen()),
  ];

  late final List<Widget> _landscapeScreens = [
    LeaderThemeScope(child: HomeScreen(onNavigate: _navigateTo)),
    const HealthLandscapeView(),
    const WorkoutLandscapeView(),
    const NutritionLandscapeView(),
    const LeaderThemeScope(child: SettingsScreen()),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = AuthScope.of(context, listen: false).currentUser;
    if (user != null && _loadedUserId != null && _loadedUserId != user.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Nạp chỉ số sức khỏe, danh mục món ăn và bài tập của người dùng.
  void _loadData() {
    if (!mounted) return;

    precacheImage(
      const ResizeImage(
        AssetImage('assets/images/exercise/bg_cali_park_hero.png'),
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
      );
    });
  }

  void _navigateTo(int index) {
    if (index < 0 || index >= _portraitScreens.length) return;
    if (index == _selectedIndex) return;

    if ((index - _selectedIndex).abs() > 1) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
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

    final pageView = PageView(
      key: _pageViewKey,
      controller: _pageController,
      onPageChanged: _onPageChanged,
      physics: const ClampingScrollPhysics(),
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
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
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
      child: Scaffold(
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
                ),
              ),
      ),
    );
  }
}
