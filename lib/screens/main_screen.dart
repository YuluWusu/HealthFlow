import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_scope.dart';
import '../data/auth_scope.dart';
import '../services/step_counter_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import 'health_screen.dart';
import 'home_screen.dart';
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
  late final PageController _pageController;

  /// Đánh dấu userId đã nạp dữ liệu để đổi tài khoản là nạp lại ngay.
  String? _loadedUserId;

  late final List<Widget> _screens = [
    LeaderThemeScope(child: HomeScreen(onNavigate: _navigateTo)),
    const HealthScreen(),
    const WorkoutScreen(),
    const NutritionScreen(),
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
    if (index < 0 || index >= _screens.length) return;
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
      child: Scaffold(
        body: PageView(
          controller: _pageController,
          onPageChanged: _onPageChanged,
          physics: const ClampingScrollPhysics(),
          children: _screens,
        ),
        bottomNavigationBar: LeaderThemeScope(
          child: AppBottomNav(
            selectedIndex: _selectedIndex,
            onItemTapped: _navigateTo,
          ),
        ),
      ),
    );
  }
}
