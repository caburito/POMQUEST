import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../offline/widgets/offline_status_banner.dart';
import '../pomodoro/widgets/pomodoro_floating_button.dart';
import '../today/providers/today_providers.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
      label: 'Home',
    ),
    (
      icon: Icons.check_box_outlined,
      selectedIcon: Icons.check_box_rounded,
      label: 'Tarefas',
    ),
    (
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
      label: 'Calendário',
    ),
  ];

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = MediaQuery.sizeOf(context).width >= 840;
    final introActive = ref.watch(introOverlayActiveProvider);
    final fab = introActive ? null : const PomodoroFloatingButton();

    if (isWide) {
      return Scaffold(
        backgroundColor: AppColors.editorialBg,
        floatingActionButton: fab,
        body: Row(
          children: [
            if (!introActive) ...[
              NavigationRail(
                backgroundColor: AppColors.editorialBg,
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onSelect,
                labelType: NavigationRailLabelType.all,
                indicatorColor: AppColors.editorialLight,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: IconButton(
                    tooltip: 'Perfil & Configurações',
                    onPressed: () => context.push('/profile'),
                    icon: const Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.editorialLight,
                      size: 26,
                    ),
                  ),
                ),
                destinations: [
                  for (final d in _destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon, color: AppColors.textSecondary),
                      selectedIcon: Icon(
                        d.selectedIcon,
                        color: AppColors.textOnCard,
                      ),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1, color: AppColors.outline),
            ],
            Expanded(
              child: SafeArea(
                child: Column(
                  children: [
                    if (!introActive) const OfflineStatusBanner(),
                    Expanded(child: navigationShell),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.editorialBg,
      body: SafeArea(
        top: !introActive,
        bottom: !introActive,
        child: Column(
          children: [
            if (!introActive) const OfflineStatusBanner(),
            Expanded(child: navigationShell),
          ],
        ),
      ),
      floatingActionButton: fab,
      bottomNavigationBar: introActive
          ? null
          : _EditorialBottomBar(
              selectedIndex: navigationShell.currentIndex,
              destinations: _destinations,
              onSelect: _onSelect,
            ),
    );
  }
}

/// Barra inferior inspirada na referência: fundo grafite escuro + pílula branca ativa.
class _EditorialBottomBar extends StatelessWidget {
  const _EditorialBottomBar({
    required this.selectedIndex,
    required this.destinations,
    required this.onSelect,
  });

  final int selectedIndex;
  final List<({IconData icon, IconData selectedIcon, String label})>
      destinations;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.editorialBg,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < destinations.length; i++)
                _NavPillItem(
                  icon: selectedIndex == i
                      ? destinations[i].selectedIcon
                      : destinations[i].icon,
                  label: destinations[i].label,
                  selected: selectedIndex == i,
                  onTap: () => onSelect(i),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavPillItem extends StatelessWidget {
  const _NavPillItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 22 : 16,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.editorialLight : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 21,
                color: selected
                    ? AppColors.textOnCard
                    : AppColors.editorialLight.withValues(alpha: 0.72),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.textOnCard,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
