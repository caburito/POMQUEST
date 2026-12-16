import 'package:material_ui/material_ui.dart';

/// Tokens de cor do POMQUEST.
///
/// Fundo grafite (nunca preto puro) e cores fortes para destacar os cards.
/// A cor do card indica a urgência; Raid tem cor própria.
abstract final class AppColors {
  static const bg = Color(0xFF1F2026);
  static const surface = Color(0xFF2A2C33);
  static const surfaceHigh = Color(0xFF34363F);
  static const outline = Color(0xFF454852);

  static const textPrimary = Color(0xFFF4F1EA);
  static const textSecondary = Color(0xFFA9ABB3);
  static const textOnCard = Color(0xFF1A1B20);

  static const urgencyHigh = Color(0xFFFF6B57); // coral · espada
  static const urgencyMedium = Color(0xFFFFD45C); // amarelo · escudo
  static const urgencyLow = Color(0xFF8EE6B5); // menta · folha

  static const raid = Color(0xFFC9A7F5); // lilás · estandarte
  static const xp = Color(0xFFFFB547); // âmbar
  static const danger = Color(0xFFFF8A7A);

  // Paleta editorial suave (referência visual + conforto sensorial TDAH/autismo)
  static const editorialBg = Color(0xFF141518);
  static const editorialLight = Color(0xFFF5F4F0);
  static const editorialYellow = Color(0xFFFDE896);
  static const editorialBlue = Color(0xFFBCEEF8);
}
