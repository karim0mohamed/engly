import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'bloc/app_bloc.dart';

import 'dart:async';

import 'screens/home_screen.dart';
import 'screens/lessons_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/phrases_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/quiz_screen.dart';
import 'screens/update_screen.dart';
import 'config/app_identity.dart';
import 'config/update_config.dart';
import 'services/update_logic.dart';
import 'services/update_service.dart';
import 'services/ads_service.dart';
import 'widgets/ad_banner.dart';
import 'services/firebase_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Fail-safe: never hold the first frame on the network. Firebase
  // initializes in the background; listeners attached early still get
  // the session through the service's broadcast stream, and the app
  // runs as guest/offline meanwhile.
  runApp(const EnglishApp());
  // Fail-safe: any initialization failure (Firebase, ads, network)
  // must never take the app down — it opens as guest/offline.
  unawaited(
    FirebaseService.instance.init().catchError((Object e) {
      debugPrint('Firebase init failed, continuing as guest: $e');
    }),
  );
  // Ads initialize in the background too; failure just means no ads.
  unawaited(
    AdsService.instance.init().catchError((Object e) {
      debugPrint('Ads init failed, continuing without ads: $e');
    }),
  );
}

class EnglishApp extends StatefulWidget {
  const EnglishApp({super.key, this.updateChecker});

  /// Test seam for the forced-update gate.
  final Future<UpdateSettings> Function()? updateChecker;

  @override
  State<EnglishApp> createState() => _EnglishAppState();
}

class _EnglishAppState extends State<EnglishApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppBloc()..add(AppStarted()),
      child: BlocBuilder<AppBloc, AppState>(
        builder: (context, state) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            navigatorObservers: [_NavigationAdObserver(), adRouteObserver],
            title: AppIdentity.name,
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: buildAppTheme(dark: false, fontScale: state.fontScale),
            darkTheme: buildAppTheme(dark: true, fontScale: state.fontScale),
            // Light only (Karim, 1.6.17): dark mode removed entirely.
            themeMode: ThemeMode.light,
            // 1.6.24: banner lives inside each content page,
            // visible while loading; no overlay, no reserved
            // space above the navigation bar.
            home: !state.loaded
                ? const Scaffold(
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text('جارٍ التحميل…'),
                        ],
                      ),
                    ),
                  )
                : UpdateGate(
                    checker: widget.updateChecker,
                    child: state.onboarded
                        ? const HomeShell()
                        : const OnboardingScreen(),
                  ),
          );
        },
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  bool get _isPro {
    try {
      return context.read<AppBloc>().state.isPro;
    } catch (_) {
      return false;
    }
  }

  void _goToTab(int tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    // Simple gate (1.6.23): count now; if due, try to show after
    // content settles. The timer is NOT cancelled by further tab
    // switches (that starved the counter in 1.6.21), and the show
    // re-checks due/ready, so it can never fire twice or blank.
    final proNow = _isPro;
    final due = AdsService.instance.registerNavigationTransition(isPro: proNow);
    final inTest = WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );
    if (due && !inTest) {
      Timer(const Duration(milliseconds: 1200), () {
        unawaited(AdsService.instance.showNavigationAdIfDue(isPro: proNow));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onGoToTab: _goToTab, bannerActive: _tab == 0),
      LessonsScreen(bannerActive: _tab == 1),
      PhrasesScreen(bannerActive: _tab == 2),
      QuizHubScreen(bannerActive: _tab == 3),
      ProfileScreen(bannerActive: _tab == 4),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _goToTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppColors.greenDark),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book, color: AppColors.greenDark),
            label: 'الدروس',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_outlined),
            selectedIcon: Icon(Icons.chat, color: AppColors.greenDark),
            label: 'العبارات',
          ),
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            selectedIcon: Icon(Icons.quiz, color: AppColors.greenDark),
            label: 'الاختبارات',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.greenDark),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}

/// Forced-update gate: checks Firebase `appConfig/update` on open.
/// Below Karim's minimum version the whole app is replaced by the
/// forced-update screen — no section is reachable. A newer but
/// non-mandatory version shows a dismissible notice once. With no
/// cache and no network the safe fallback lets the app open.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child, this.checker});

  final Widget child;

  /// Test seam; defaults to the real Firebase check.
  final Future<UpdateSettings> Function()? checker;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  UpdateSettings? _settings;
  bool _optionalShown = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    UpdateSettings settings;
    try {
      settings =
          await (widget.checker?.call() ?? UpdateService.instance.check())
              .timeout(const Duration(seconds: 8));
    } catch (_) {
      settings = UpdateSettings.fallback;
    }
    if (!mounted) return;
    setState(() => _settings = settings);
    if (settings.decisionFor(UpdateConfig.currentVersionCode) ==
            UpdateDecision.optional &&
        !_optionalShown) {
      _optionalShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showOptionalUpdateDialog(context, settings);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    // While the check resolves the app opens normally (never held on
    // the network); a cached lock resolves first and replaces the
    // whole app, and a remote lock does the same on arrival.
    if (settings == null) return widget.child;
    if (settings.decisionFor(UpdateConfig.currentVersionCode) ==
        UpdateDecision.forced) {
      return ForcedUpdateScreen(settings: settings);
    }
    return widget.child;
  }
}

/// Counts pushed-page transitions and back navigation too
/// (1.6.24: returning counts as a transition), not only
/// bottom-tab switches. Count immediately; a due video shows
/// ready-only after content settles, with pending re-checks in
/// AdsService — never a white page.
class _NavigationAdObserver extends NavigatorObserver {
  bool _seenFirst = false;

  bool get _isPro {
    try {
      final ctx = navigator?.context;
      if (ctx != null) return ctx.read<AppBloc>().state.isPro;
    } catch (_) {}
    return false;
  }

  void _countTransition() {
    final proNow = _isPro;
    final due = AdsService.instance.registerNavigationTransition(isPro: proNow);
    final inTest = WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );
    if (due && !inTest) {
      Timer(const Duration(milliseconds: 1200), () {
        unawaited(AdsService.instance.showNavigationAdIfDue(isPro: proNow));
      });
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (route is! PageRoute) return;
    if (!_seenFirst) {
      _seenFirst = true;
      return;
    }
    if (route.settings.name == 'auth') return;
    _countTransition();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (route is! PageRoute) return;
    if (route.settings.name == 'auth') return;
    // Back navigation counts as a transition (1.6.24).
    _countTransition();
  }
}
