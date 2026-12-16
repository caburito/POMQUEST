import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/login_screen.dart';
import '../../features/boards/board_detail_screen.dart';
import '../../features/boards/boards_screen.dart';
import '../../features/boards/card_detail_screen.dart';
import '../../features/calendar/calendar_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../features/stats/stats_screen.dart';
import '../../features/today/today_screen.dart';
import '../config/supabase_provider.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  // Assiste apenas o booleano de login para não recriar o GoRouter em refresh de token.
  final hasSession = ref.watch(
    currentSessionProvider.select((session) => session != null),
  );
  final isPreview = ref.watch(previewModeProvider);
  final isSignedIn = hasSession || isPreview;

  final router = GoRouter(
    initialLocation: isSignedIn ? '/today' : '/login',
    redirect: (context, state) {
      final onLogin = state.matchedLocation == '/login';
      if (!isSignedIn && !onLogin) return '/login';
      if (isSignedIn && onLogin) return '/today';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/stats',
        builder: (context, state) {
          final period = state.uri.queryParameters['period'] == 'week'
              ? StatsPeriod.week
              : StatsPeriod.month;
          return StatsScreen(initialPeriod: period);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/boards',
                builder: (context, state) => const BoardsScreen(),
                routes: [
                  GoRoute(
                    path: ':boardId',
                    builder: (context, state) => BoardDetailScreen(
                      boardId: state.pathParameters['boardId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'cards/:cardId',
                        builder: (context, state) => CardDetailScreen(
                          boardId: state.pathParameters['boardId']!,
                          cardId: state.pathParameters['cardId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendar',
                builder: (context, state) => const CalendarScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
