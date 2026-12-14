import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../config/supabase_provider.dart';
import '../theme/app_colors.dart';

enum PreviewDeviceMode { web, android }

final previewDeviceModeProvider =
    NotifierProvider<PreviewDeviceModeNotifier, PreviewDeviceMode>(
      PreviewDeviceModeNotifier.new,
    );

class PreviewDeviceModeNotifier extends Notifier<PreviewDeviceMode> {
  @override
  PreviewDeviceMode build() => PreviewDeviceMode.web;

  void select(PreviewDeviceMode mode) => state = mode;
}

/// Na versão Web (em telas >= 600 px), exibe uma barra discreta no topo
/// permitindo alternar ao vivo entre a visão Web larga e a simulação fiel
/// de um celular Android (390x844, barra inferior e navegação pelo polegar).
class ViewportPreviewFrame extends ConsumerWidget {
  const ViewportPreviewFrame({required this.child, super.key});

  final Widget child;

  static const _phoneWidth = 390.0;
  static const _phoneHeight = 844.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminUserProvider);
    final outerMedia = MediaQuery.of(context);
    final isRealMobileDevice =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        outerMedia.size.shortestSide < 600 ||
        outerMedia.size.width < 768;

    // Só a conta Admin em computador (desktop/notebook) pode alternar entre Web e App Android.
    // Demais contas, visitantes sem conta e celulares reais abrem sempre na visão nativa padrão.
    if (!kIsWeb || !isAdmin || isRealMobileDevice) {
      return child;
    }

    final mode = ref.watch(previewDeviceModeProvider);

    return ColoredBox(
      color: const Color(0xFF141519),
      child: Column(
        children: [
          _PreviewModeToolbar(
            mode: mode,
            onChanged: (m) =>
                ref.read(previewDeviceModeProvider.notifier).select(m),
          ),
          Expanded(
            child: mode == PreviewDeviceMode.web
                ? child
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 12,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _AndroidPhoneShell(
                          width: _phoneWidth,
                          height: _phoneHeight,
                          outerMedia: outerMedia,
                          child: child,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PreviewModeToolbar extends StatelessWidget {
  const _PreviewModeToolbar({required this.mode, required this.onChanged});

  final PreviewDeviceMode mode;
  final ValueChanged<PreviewDeviceMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.outline, width: 0.8),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.shield_outlined, size: 18, color: AppColors.xp),
            const SizedBox(width: 8),
            const Text(
              'POMQUEST Preview',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            _ModeButton(
              icon: Icons.desktop_windows_outlined,
              label: 'Versão Web',
              selected: mode == PreviewDeviceMode.web,
              onTap: () => onChanged(PreviewDeviceMode.web),
            ),
            const SizedBox(width: 6),
            _ModeButton(
              icon: Icons.phone_android_rounded,
              label: 'App Android',
              selected: mode == PreviewDeviceMode.android,
              onTap: () => onChanged(PreviewDeviceMode.android),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.xp : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? AppColors.textOnCard : AppColors.textPrimary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.textOnCard : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AndroidPhoneShell extends StatelessWidget {
  const _AndroidPhoneShell({
    required this.width,
    required this.height,
    required this.outerMedia,
    required this.child,
  });

  final double width;
  final double height;
  final MediaQueryData outerMedia;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const statusBarHeight = 28.0;
    const gestureBarHeight = 18.0;
    final innerHeight = height - statusBarHeight - gestureBarHeight;

    final phoneMedia = outerMedia.copyWith(
      size: Size(width, innerHeight),
      padding: EdgeInsets.zero,
      viewPadding: EdgeInsets.zero,
    );

    return Container(
      width: width + 20,
      height: height + 20,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0F12),
        borderRadius: BorderRadius.circular(44),
        border: Border.all(color: AppColors.outline, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 32,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(34),
        child: ColoredBox(
          color: AppColors.bg,
          child: Column(
            children: [
              // Barra de status Android
              Container(
                height: statusBarHeight,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                color: AppColors.bg,
                child: Row(
                  children: [
                    const Text(
                      '12:30',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0E0F12),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.signal_cellular_4_bar_rounded,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.wifi_rounded,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.battery_full_rounded,
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
              // Viewport interno do app Android
              SizedBox(
                width: width,
                height: innerHeight,
                child: MediaQuery(
                  data: phoneMedia,
                  child: Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(platform: TargetPlatform.android),
                    child: child,
                  ),
                ),
              ),
              // Barra de gesto inferior do Android
              Container(
                height: gestureBarHeight,
                color: AppColors.surface,
                alignment: Alignment.center,
                child: Container(
                  width: 108,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.textSecondary.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
