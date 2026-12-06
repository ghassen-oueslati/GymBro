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

ThemeData _theme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: b == Brightness.light ? _seed : const Color(0xFF1B2FA8),
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(
          fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
  );
}

class OverloadApp extends StatelessWidget {
  const OverloadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Overload',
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
          NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Calendar'),
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'Workouts'),
          NavigationDestination(icon: Icon(Icons.trending_up), label: 'Progress'),
          NavigationDestination(icon: Icon(Icons.group), label: 'People'),
        ],
      ),
    );
  }
}
