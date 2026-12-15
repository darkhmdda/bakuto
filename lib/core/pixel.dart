import 'dart:math' as math;
import 'dart:ui';

/// Zona segura: todo lo importante cabe en 240×480 y va centrado.
/// El lienzo crece hasta llenar la pantalla (más fondo), sin pasar del máximo.
///
/// 240 de ancho da escalados enteros exactos en los anchos de móvil más
/// comunes: 720 → ×3, 1080 → ×4 (270 de ancho), 1440 → ×6.
const int kBaseWidth = 240;
const int kBaseHeight = 480;

/// A partir de aquí ya no crece el lienzo y aparecen bandas (tablets).
const int kMaxWidth = 320;
const int kMaxHeight = 720;

/// Cómo se coloca el lienzo pixel dentro de la pantalla física.
class PixelLayout {
  const PixelLayout({
    required this.scale,
    required this.width,
    required this.height,
  });

  /// Factor entero: cada píxel del juego ocupa `scale`×`scale` píxeles físicos.
  final int scale;

  /// Tamaño del lienzo en píxeles del juego.
  final int width;
  final int height;

  /// Calcula el mayor escalado entero que cabe en una pantalla de
  /// `physicalWidth`×`physicalHeight` píxeles físicos.
  factory PixelLayout.fit(double physicalWidth, double physicalHeight) {
    final scale = math.max(
      1,
      math.min(physicalWidth ~/ kBaseWidth, physicalHeight ~/ kBaseHeight),
    );
    final width = (physicalWidth ~/ scale).clamp(kBaseWidth, kMaxWidth);
    final height = (physicalHeight ~/ scale).clamp(kBaseHeight, kMaxHeight);
    return PixelLayout(scale: scale, width: width, height: height);
  }

  /// Desplazamiento vertical para centrar la zona segura de 480 px.
  int get safeTop => (height - kBaseHeight) ~/ 2;
}

/// Paleta de Bakuto: garito japonés nocturno.
/// Mantenerla limitada; todo color nuevo se añade aquí.
abstract final class Palette {
  // Noche y madera
  static const night = Color(0xFF0B0A14);
  static const nightBlue = Color(0xFF161530);
  static const dusk = Color(0xFF26234A);
  static const woodDark = Color(0xFF2A1A17);
  static const wood = Color(0xFF4A2C22);
  static const woodLight = Color(0xFF7A4A32);

  // Tapete
  static const feltDark = Color(0xFF0E3B2E);
  static const felt = Color(0xFF17563F);

  // Farolillos y neón
  static const lanternDark = Color(0xFF7A1424);
  static const lantern = Color(0xFFC8283A);
  static const lanternGlow = Color(0xFFFF6B4A);
  static const neonPink = Color(0xFFFF4FA3);
  static const neonCyan = Color(0xFF4FE3FF);

  // Oro (fichas, premios)
  static const goldDark = Color(0xFF8A5A12);
  static const gold = Color(0xFFE8B23A);
  static const goldLight = Color(0xFFFFE08A);

  // Texto y UI
  static const paper = Color(0xFFF2E6CF);
  static const ink = Color(0xFF14101C);
  static const grey = Color(0xFF6E6A86);
  static const greyLight = Color(0xFFA8A4C0);
}
