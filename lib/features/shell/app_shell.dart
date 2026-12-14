import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (
      icon: Icons.today_outlined,
      selectedIcon: Icons.today_rounded,
      label: 'Hoje',
    ),
    (
      icon: Icons.view_kanban_outlined,
      selectedIcon: Icons.view_kanban_rounded,
      label: 'Quadros',
    ),
    (
      icon: Icons.shield_outlined,
      selectedIcon: Icons.shield_rounded,
      label: 'Perfil',
    ),
    (
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      label: 'Config.',
    ),
  ];

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _onPomodoroFabPressed(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pomodoro flutuante chega completo na Fase 3.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final fab = FloatingActionButton(
      tooltip: 'Iniciar Pomodoro',
      onPressed: () => _onPomodoroFabPressed(context),
      child: const Icon(Icons.timer_rounded, size: 28),
    );

    if (isWide) {
      return Scaffold(
        floatingActionButton: fab,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelect,
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Icon(
                  Icons.shield_outlined,
                  color: AppColors.xp,
                  size: 28,
                ),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon, color: AppColors.xp),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1, color: AppColors.outline),
            Expanded(child: SafeArea(child: navigationShell)),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(child: navigationShell),
      floatingActionButton: fab,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onSelect,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon, color: AppColors.xp),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
