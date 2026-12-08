import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/app_store.dart';
import 'screens/calendar_screen.dart';
import 'screens/people_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/session_screen.dart';
import 'screens/today_screen.dart';
import 'screens/workouts_screen.dart';

// Brand colours come from the logo: lime on near-black.
const kLime = Color(0xFFA6FF0A);
const _limeDeep = Color(0xFF3D7A00); // lime that passes contrast on white
const _seed = kLime;

// Neutral base (60%), ink (30%), lime accent (10%).
const _lightBg = Color(0xFFF6F7FB);
const _darkBg = Color(0xFF0B0E14);

ThemeData _theme(Brightness b) {
  final dark = b == Brightness.dark;
  final primary = dark ? kLime : _limeDeep;
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b).copyWith(
    surface: dark ? _darkBg : _lightBg,
    primary: primary,
    onPrimary: dark ? const Color(0xFF0B0E14) : Colors.white,
    primaryContainer: primary.withValues(alpha: dark ? 0.24 : 0.14),
    onPrimaryContainer: dark ? kLime : const Color(0xFF1E3D00),
  );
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
      color: dark ? const Color(0xFF151A24) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
            color: primary.withValues(alpha: dark ? 0.16 : 0.08), width: 1),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: dark ? const Color(0xFF10141D) : Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: primary.withValues(alpha: dark ? 0.28 : 0.16),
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
      side: BorderSide(color: primary.withValues(alpha: 0.2)),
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
      themeMode: switch (context.select<AppStore, String>((s) => s.settings.themeMode)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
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
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('assets/logo.png',
                  width: 40, height: 40, semanticLabel: 'GymBro logo'),
            ),
          ),
        ],
      ),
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
