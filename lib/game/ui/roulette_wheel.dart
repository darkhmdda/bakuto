import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../core/pixel.dart';
import '../../games/roulette/roulette.dart';

/// Fotogramas de la rueda de la ruleta, dibujados píxel a píxel al cargar.
///
/// No se rota ningún sprite: cada fotograma se calcula desde cero con la
/// rueda girada un poco más, así todos quedan nítidos y a píxel entero.
class WheelFrames {
  WheelFrames._(this.variant, this.radius, this.frames, this.perPocket);

  final RouletteVariant variant;
  final int radius;
  final int perPocket;
  final List<ui.Image> frames;

  int get size => 2 * radius + 1;

  /// Ángulo (radianes, sentido horario desde arriba) que gira la rueda entre
  /// dos fotogramas consecutivos.
  double get frameStep => 2 * math.pi / frames.length;

  /// Ángulo de una casilla dentro de la rueda.
  double get pocketStep => 2 * math.pi / variant.pockets;

  /// Centro de la casilla de [pocket], medido desde el borde de la casilla 0
  /// con la rueda sin girar.
  double centerOf(int pocket) =>
      (variant.wheel.indexOf(pocket) + 0.5) * pocketStep;

  /// Radio de la pista de la bola y de las casillas.
  double get trackRadius => radius - 6.0;
  double get pocketRadius => radius - 15.0;

  static Future<WheelFrames> build(
    RouletteVariant variant, {
    int radius = 56,
    int perPocket = 2,
  }) async {
    final n = variant.pockets * perPocket;
    // Todos a la vez: el motor los decodifica en paralelo.
    final frames = await Future.wait([
      for (var k = 0; k < n; k++) _frame(variant, radius, 2 * math.pi * k / n),
    ]);
    return WheelFrames._(variant, radius, frames, perPocket);
  }

  static Future<ui.Image> _frame(RouletteVariant v, int radius, double turn) {
    final size = 2 * radius + 1;
    final px = Uint8List(size * size * 4);
    final step = 2 * math.pi / v.pockets;
    final r2 = radius.toDouble();

    void set(int x, int y, ui.Color c) {
      final i = (y * size + x) * 4;
      px[i] = (c.r * 255).round();
      px[i + 1] = (c.g * 255).round();
      px[i + 2] = (c.b * 255).round();
      px[i + 3] = 255;
    }

    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final dx = x - radius.toDouble();
        final dy = y - radius.toDouble();
        final r = math.sqrt(dx * dx + dy * dy);
        if (r > r2 + 0.5) continue;
        // Ángulo en sentido horario desde arriba, relativo a la rueda.
        var a = math.atan2(dx, -dy) - turn;
        a %= 2 * math.pi;
        final ui.Color c;
        if (r > r2 - 2) {
          c = Palette.woodLight; // aro exterior
        } else if (r > r2 - 4) {
          c = Palette.wood;
        } else if (r > r2 - 10) {
          c = Palette.woodDark; // pista de la bola
        } else if (r > r2 - 11) {
          c = Palette.goldDark;
        } else if (r > r2 - 21) {
          final i = (a / step).floor() % v.pockets;
          final edge = (a - i * step) * r;
          final pocket = v.wheel[i];
          if (edge < 1) {
            c = Palette.gold; // separador entre casillas
          } else if (isGreen(pocket)) {
            c = Palette.felt;
          } else {
            c = isRed(pocket) ? Palette.lantern : Palette.ink;
          }
        } else if (r > r2 - 22) {
          c = Palette.goldDark;
        } else if (r > 12) {
          // Cono de madera con radios dorados que giran con la rueda.
          final spoke = (a / (2 * math.pi / 8)) % 1;
          c = (spoke < 0.06 || spoke > 0.94) && r > 14
              ? Palette.goldDark
              : (r > r2 - 30 ? Palette.wood : Palette.woodLight);
        } else if (r > 9) {
          c = Palette.goldDark;
        } else {
          c = r < 3 ? Palette.goldLight : Palette.gold; // eje
        }
        set(x, y, c);
      }
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      px,
      size,
      size,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }
}
