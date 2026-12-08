import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/app_store.dart';
import 'screens/calendar_screen.dart';
import 'screens/people_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/session_screen.dart';
import 'screens/today_screen.dart';
import 'screens/workouts_screen.dart';

const _seed = Color(0xFF2643E9);

// Neutral base (60%), ink (30%), cobalt accent (10%).
const _lightBg = Color(0xFFF6F7FB);
const _darkBg = Color(0xFF0E1220);

ThemeData _theme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b)
      .copyWith(surface: dark ? _darkBg : _lightBg);
  final ink = dark ? const Color(0xFFF1F3FA) : const Color(0xFF11162A);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? _darkBg : _lightBg,
    // One family, two weights (w500 / w800), four sizes (12 / 15 / 22 / 34).
    textTheme: Typography.material2021().black.apply(
          bodyColor: ink,
          displayColor: ink,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: ink,
      titleTextStyle: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: ink),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: dark ? const Color(0xFF181E33) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
            color: _seed.withValues(alpha: dark ? 0.18 : 0.06), width: 1),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: dark ? const Color(0xFF141A2E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: _seed.withValues(alpha: dark ? 0.35 : 0.12),
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
      side: BorderSide(color: _seed.withValues(alpha: 0.12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      isDense: true,
    ),
  );
}

class GymBroApp extends StatelessWidget {
  const GymBroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GymBro',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;

  static const _titles = ['Today', 'Calendar', 'Workouts', 'Progress', 'People'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = context.read<AppStore>();
      store.startStepTracking();
      if (store.active != null) openSession(context);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      context.read<AppStore>().flush();
    }
  }

  void goTo(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      TodayScreen(onOpenCalendar: () => goTo(1)),
      const CalendarScreen(),
      const WorkoutsScreen(),
      const ProgressScreen(),
      const PeopleScreen(),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_tab])),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: goTo,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.fitness_center_rounded), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Calendar'),
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'Workouts'),
          NavigationDestination(icon: Icon(Icons.trending_up), label: 'Progress'),
          NavigationDestination(icon: Icon(Icons.group), label: 'People'),
        ],
      ),
    );
  }
}
