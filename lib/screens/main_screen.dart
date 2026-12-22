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

/// Khung chÃ­nh cá»§a á»©ng dá»¥ng sau khi Ä‘Äƒng nháº­p: 5 tab theo báº£n thiáº¿t káº¿
/// (Trang chá»§, Sá»©c khá»e, Táº­p luyá»‡n, Dinh dÆ°á»¡ng, CÃ i Ä‘áº·t).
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

  /// TÃ¹y chá»n thanh Ä‘iá»u hÆ°á»›ng khi Ä‘iá»‡n thoáº¡i náº±m ngang:
  /// - [_isNavOnRight]: Ä‘áº©y thanh Ä‘iá»u hÆ°á»›ng sang trÃ¡i hoáº·c pháº£i mÃ n hÃ¬nh.
  /// - [_isNavCollapsed]: thu nhá» thÃ nh nÃºt ná»•i gá»n á»Ÿ gÃ³c mÃ n hÃ¬nh.
  bool _isNavOnRight = false;
  bool _isNavCollapsed = false;
  AuthRepository? _authRef;

  /// ÄÃ¡nh dáº¥u userId Ä‘Ã£ náº¡p dá»¯ liá»‡u Ä‘á»ƒ Ä‘á»•i tÃ i khoáº£n lÃ  náº¡p láº¡i ngay.
  String? _loadedUserId;
  bool _authListenerAttached = false;

  /// CÃ¡c GlobalKey cho 5 nÃºt Ä‘iá»u hÆ°á»›ng (tÃ¡ch riÃªng dá»c/ngang trÃ¡nh trÃ¹ng key khi xoay mÃ¡y).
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

  /// Náº¡p chá»‰ sá»‘ sá»©c khá»e, danh má»¥c mÃ³n Äƒn vÃ  bÃ i táº­p cá»§a ngÆ°á»i dÃ¹ng.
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
    // Äáº¿m bÆ°á»›c chÃ¢n thá»±c táº¿ (xin quyá»n váº­n Ä‘á»™ng láº§n Ä‘áº§u, lá»—i thÃ¬ bá» qua).
    app.steps.start(userId: user.id, health: app.health).ignore();
    app.nutrition.loadCatalog();
    app.workout.loadCatalog();
    app.workout.loadForUser(user.id, seedIfEmpty: isDemo);
    // MÃ¡y má»›i chÆ°a cÃ³ dá»¯ liá»‡u thÃ¬ kÃ©o tá»« Firestore vá» rá»“i má»›i náº¡p ngÃ y hÃ´m nay.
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

    // Tá»± Ä‘á»™ng kÃ­ch hoáº¡t HÆ°á»›ng dáº«n tÆ°Æ¡ng tÃ¡c báº¯t buá»™c cho tÃ i khoáº£n má»›i táº¡o.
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

    // Khi xoay dá»c <-> ngang, Ä‘áº£m báº£o PageController luÃ´n neo Ä‘Ãºng tab Ä‘ang chá»n
    // (khÃ´ng bao giá» bá»‹ nháº£y ngáº§m vá» trang 0 - Trang chá»§).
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
        // Äang cháº¡y hÆ°á»›ng dáº«n tÆ°Æ¡ng tÃ¡c báº¯t buá»™c thÃ¬ khÃ´ng cho báº¥m Back thoÃ¡t ngang.
        if (InteractiveTourService.instance.isActive) return;
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('ThoÃ¡t á»©ng dá»¥ng'),
            content: const Text('Báº¡n cÃ³ cháº¯c cháº¯n muá»‘n thoÃ¡t HealthFlow?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('KhÃ´ng'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('CÃ³'),
              ),
            ],
          ),
        );
        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      // DÃ¹ng chung má»™t cáº¥u trÃºc cÃ¢y Scaffold -> Row -> Expanded -> Stack cho cáº£
      // dá»c vÃ  ngang Ä‘á»ƒ PageView khÃ´ng bao giá» bá»‹ há»§y & dá»±ng láº¡i vá» trang 0 khi xoay mÃ¡y.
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
                        'ÄÃ£ táº¯t hÆ°á»›ng dáº«n. Báº¡n cÃ³ thá»ƒ xem láº¡i báº¥t cá»© lÃºc nÃ o trong CÃ i Ä‘áº·t.',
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
