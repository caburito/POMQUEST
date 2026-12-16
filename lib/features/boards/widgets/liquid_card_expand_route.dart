import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../card_detail_screen.dart';

/// Abre o detalhe do card em tela cheia com uma animação líquida orgânica,
/// expandindo a partir da posição e cor exatas do card tocado até preencher a tela.
Future<void> openCardLiquidFullscreen({
  required BuildContext context,
  required Rect sourceRect,
  required Color cardColor,
  required String boardId,
  required String cardId,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 480),
      reverseTransitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (context, animation, secondaryAnimation) => CardDetailScreen(
        boardId: boardId,
        cardId: cardId,
        fullscreenOverlay: true,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final screen = MediaQuery.sizeOf(context);
        final fullRect = Offset.zero & screen;

        final morphCurve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeInOutCubicEmphasized,
          reverseCurve: Curves.easeInCubic,
        );
        final contentFade = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.32, 0.92, curve: Curves.easeOut),
          reverseCurve: const Interval(0.0, 0.45, curve: Curves.easeIn),
        );

        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = morphCurve.value.clamp(0.0, 1.0);
            final rect = Rect.lerp(sourceRect, fullRect, t) ?? fullRect;
            // Onda líquida suave nas bordas durante o meio da expansão (0 no início e 0 no fim)
            final waveAmplitude = math.sin(t * math.pi) * 24.0;
            final cornerRadius = AppRadii.card * (1.0 - t);

            return Stack(
              children: [
                Positioned.fromRect(
                  rect: rect,
                  child: ClipPath(
                    clipper: _LiquidMorphClipper(
                      radius: cornerRadius,
                      waveAmplitude: waveAmplitude,
                      phase: t * math.pi * 1.5,
                    ),
                    child: ColoredBox(
                      color: Color.lerp(cardColor, AppColors.bg, t) ??
                          AppColors.bg,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Halo líquido na cor do card que se dissolve conforme o conteúdo entra
                          Opacity(
                            opacity: (1.0 - contentFade.value).clamp(0.0, 1.0),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    cardColor,
                                    Color.lerp(cardColor, AppColors.bg, 0.35) ??
                                        cardColor,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Opacity(
                            opacity: contentFade.value,
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              minWidth: screen.width,
                              maxWidth: screen.width,
                              minHeight: screen.height,
                              maxHeight: screen.height,
                              child: child,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}

class _LiquidMorphClipper extends CustomClipper<Path> {
  const _LiquidMorphClipper({
    required this.radius,
    required this.waveAmplitude,
    required this.phase,
  });

  final double radius;
  final double waveAmplitude;
  final double phase;

  @override
  Path getClip(Size size) {
    if (waveAmplitude.abs() < 0.5 && radius < 0.5) {
      return Path()..addRect(Offset.zero & size);
    }

    final w = size.width;
    final h = size.height;
    final r = radius.clamp(0.0, math.min(w, h) / 2);
    final bulge = waveAmplitude * 0.65;
    final sway = math.sin(phase) * (waveAmplitude * 0.35);

    return Path()
      ..moveTo(r, 0)
      ..quadraticBezierTo(w * 0.5 + sway, -bulge * 0.25, w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..quadraticBezierTo(w + bulge * 0.25, h * 0.5, w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..quadraticBezierTo(w * 0.5 - sway, h + bulge * 0.25, r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..quadraticBezierTo(-bulge * 0.25, h * 0.5, 0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _LiquidMorphClipper oldClipper) {
    return oldClipper.radius != radius ||
        oldClipper.waveAmplitude != waveAmplitude ||
        oldClipper.phase != phase;
  }
}
