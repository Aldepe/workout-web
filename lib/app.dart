import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/stats/presentation/records_screen.dart';
import 'features/stats/presentation/weekly_stats_screen.dart';
import 'features/workouts/presentation/history_screen.dart';
import 'ui/adaptive_shell.dart';
import 'ui/theme.dart';

class WorkoutApp extends ConsumerWidget {
  const WorkoutApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return MaterialApp(
      title: 'Workout',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: switch (auth) {
        SignedIn() => const HomeShell(),
        SignedOut(:final message) => LoginScreen(message: message),
      },
    );
  }
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _index = 0;

  static const _destinations = <ShellDestination>[
    (icon: LucideIcons.history, label: 'Historial'),
    (icon: LucideIcons.chartColumn, label: 'Semana'),
    (icon: LucideIcons.trophy, label: 'Récords'),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final email = auth is SignedIn ? auth.email : '';
    return AdaptiveShell(
      brand: LucideIcons.dumbbell,
      title: 'workout',
      destinations: _destinations,
      index: _index,
      onSelect: (i) => setState(() => _index = i),
      actions: [
        IconButton(
          tooltip: 'Cerrar sesión ($email)',
          icon: const Icon(LucideIcons.logOut),
          onPressed: () => ref.read(authControllerProvider.notifier).logout(),
        ),
      ],
      // Only the visible tab is mounted: Riverpod 3 pauses hidden consumers, so an
      // IndexedStack would keep stale data on screen (troubleshooting #12).
      body: switch (_index) {
        0 => const HistoryScreen(),
        1 => const WeeklyStatsScreen(),
        _ => const RecordsScreen(),
      },
    );
  }
}
