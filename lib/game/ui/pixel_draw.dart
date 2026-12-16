import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/text.dart';

import '../../core/pixel.dart';

/// Utilidades para dibujar con rectángulos a píxel entero, sin suavizado.
abstract final class Px {
  static final Paint _paint = Paint()..isAntiAlias = false;

  static void rect(Canvas c, num x, num y, num w, num h, Color color) {
    _paint.color = color;
    c.drawRect(
      Rect.fromLTWH(
        x.roundToDouble(),
        y.roundToDouble(),
        w.roundToDouble(),
        h.roundToDouble(),
      ),
      _paint,
    );
  }

  /// Caja con borde de 1 px, relleno y un brillo de 1 px arriba.
  static void box(
    Canvas c,
    num x,
    num y,
    num w,
    num h, {
    required Color fill,
    Color border = Palette.ink,
    Color? highlight,
  }) {
    rect(c, x, y, w, h, border);
    rect(c, x + 1, y + 1, w - 2, h - 2, fill);
    if (highlight != null) rect(c, x + 1, y + 1, w - 2, 1, highlight);
  }

  /// Círculo relleno de radio [r] centrado en ([cx], [cy]), hecho de filas.
  static void disc(Canvas c, num cx, num cy, int r, Color color) {
    for (var dy = -r; dy <= r; dy++) {
      final half = (math.sqrt(r * r - dy * dy) + 0.3).floor();
      rect(c, cx - half, cy + dy, 2 * half + 1, 1, color);
    }
  }

  /// Ficha dorada de 7×7.
  static void coin(Canvas c, num x, num y) {
    rect(c, x + 2, y, 3, 1, Palette.goldDark);
    rect(c, x + 1, y + 1, 5, 5, Palette.gold);
    rect(c, x, y + 2, 7, 3, Palette.gold);
    rect(c, x + 2, y + 6, 3, 1, Palette.goldDark);
    rect(c, x + 2, y + 2, 2, 2, Palette.goldLight);
    rect(c, x + 3, y + 3, 1, 1, Palette.goldDark);
  }
}

/// Fuentes del juego.
abstract final class PixelFont {
  /// Texto general: Silkscreen, diseñada para 8 px.
  static TextPaint body({Color color = Palette.paper, double size = 8}) =>
      TextPaint(
        style: TextStyle(
          fontFamily: 'Silkscreen',
          fontSize: size,
          color: color,
        ),
      );

  /// Títulos y kanji: DotGothic16, diseñada para 16 px.
  static TextPaint title({Color color = Palette.paper, double size = 16}) =>
      TextPaint(
        style: TextStyle(
          fontFamily: 'DotGothic16',
          fontSize: size,
          color: color,
        ),
      );
}
