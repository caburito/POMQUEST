import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../card_detail_screen.dart';

/// Abre o detalhe do card em tela cheia com uma animação líquida radial:
/// 1) Nasce no centro exato do card e inunda 100% da tela com a cor do card;
/// 2) Só depois que a tela inteira é preenchida pela cor do card, o conteúdo aparece suavemente.
Future<void> openCardLiquidFullscreen({
  required BuildContext context,
  required Rect sourceRect,
  required Color cardColor,
  required String boardId,
  required String cardId,
  bool calmMode = false,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black54,
      transitionDuration: Duration(milliseconds: calmMode ? 180 : 540),
      reverseTransitionDuration: Duration(milliseconds: calmMode ? 150 : 380),
      pageBuilder: (context, animation, secondaryAnimation) => CardDetailScreen(
        boardId: boardId,
        cardId: cardId,
        fullscreenOverlay: true,
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (calmMode) {
          return FadeTransition(opacity: animation, child: child);
        }

        final screen = MediaQuery.sizeOf(context);
        final center = sourceRect.center;
        // Raio máximo até o canto mais distante da tela
        final maxRadius = [
          (center - Offset.zero).distance,
          (center - Offset(screen.width, 0)).distance,
          (center - Offset(0, screen.height)).distance,
          (center - Offset(screen.width, screen.height)).distance,
        ].reduce(math.max) * 1.12;

        // Fase 1 (0.0 -> 0.58): gota líquida nasce no centro e inunda a tela toda na cor do card
        final liquidFill = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.58, curve: Curves.easeInOutCubic),
          reverseCurve: const Interval(0.25, 1.0, curve: Curves.easeInCubic),
        );

        // Fase 2 (0.54 -> 1.0): depois da cor preencher a tela, o conteúdo surge suavemente
        final contentFade = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.54, 1.0, curve: Curves.easeOut),
          reverseCurve: const Interval(0.0, 0.35, curve: Curves.easeIn),
        );

        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = liquidFill.value.clamp(0.0, 1.0);
            final radius = 16.0 + (maxRadius - 16.0) * t;
            final wobble = math.sin(t * math.pi) * 18.0;

            return ClipPath(
              clipper: _RadialLiquidClipper(
                center: center,
                radius: radius,
                wobble: wobble,
                phase: t * math.pi * 2.0,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: cardColor),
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
            );
          },
        );
      },
    ),
  );
}

class _RadialLiquidClipper extends CustomClipper<Path> {
  const _RadialLiquidClipper({
    required this.center,
    required this.radius,
    required this.wobble,
    required this.phase,
  });

  final Offset center;
  final double radius;
  final double wobble;
  final double phase;

  @override
  Path getClip(Size size) {
    if (wobble.abs() < 0.5) {
      return Path()
        ..addOval(Rect.fromCircle(center: center, radius: radius));
    }

    const segments = 24;
    final path = Path();
    for (var i = 0; i <= segments; i++) {
      final angle = (i / segments) * math.pi * 2;
      final offset = math.sin(angle * 4 + phase) * wobble;
      final r = (radius + offset).clamp(4.0, double.infinity);
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _RadialLiquidClipper oldClipper) {
    return oldClipper.radius != radius ||
        oldClipper.wobble != wobble ||
        oldClipper.center != center;
  }
}
