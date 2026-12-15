import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import 'pixel_draw.dart';

/// Fondo común: cielo nocturno por bandas, estrellas, tejado y farolillos.
class NightBackdrop extends PositionComponent with HasGameReference {
  NightBackdrop({this.lanterns = true}) : super(priority: -100);

  final bool lanterns;
  late final List<(int, int)> _stars;
  double _t = 0;

  @override
  Future<void> onLoad() async {
    size = game.size;
    final rnd = math.Random(8); // fijo: las estrellas no cambian de sitio
    _stars = List.generate(
      40,
      (_) => (rnd.nextInt(size.x.toInt()), rnd.nextInt(size.y ~/ 2)),
    );
  }

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;

    // Cielo en bandas (degradado "a escalones", muy pixel).
    const bands = [Palette.night, Palette.nightBlue, Palette.dusk];
    final bandH = (h / 2 / bands.length).ceil();
    for (var i = 0; i < bands.length; i++) {
      Px.rect(canvas, 0, i * bandH, w, bandH, bands[i]);
    }
    Px.rect(canvas, 0, bandH * bands.length, w, h, Palette.woodDark);

    // Estrellas que parpadean.
    for (var i = 0; i < _stars.length; i++) {
      final (x, y) = _stars[i];
      final on = ((_t * 1.5 + i * 0.37) % 3) > 0.4;
      Px.rect(canvas, x, y, 1, 1, on ? Palette.greyLight : Palette.dusk);
    }

    // Suelo de tatami: líneas horizontales.
    for (var y = (h * 0.62).round(); y < h; y += 12) {
      Px.rect(canvas, 0, y, w, 1, Palette.wood);
    }

    if (lanterns) {
      // A los lados del cartel de neón, bajo la barra superior.
      final y = ((h - kBaseHeight) / 2).floor() + 50;
      final glow = (math.sin(_t * 2) + 1) / 2 > 0.5;
      _lantern(canvas, 18, y, glow);
      _lantern(canvas, w - 32, y, !glow);
    }
  }

  /// Chōchin (farolillo de papel) de 14×22.
  void _lantern(Canvas c, num x, num y, bool bright) {
    Px.rect(c, x + 6, y - 10, 2, 10, Palette.ink); // cuerda
    Px.rect(c, x + 3, y, 8, 2, Palette.ink); // tapa
    Px.rect(c, x + 1, y + 2, 12, 16, Palette.lanternDark);
    Px.rect(
      c,
      x,
      y + 4,
      14,
      12,
      bright ? Palette.lanternGlow : Palette.lantern,
    );
    Px.rect(
      c,
      x + 2,
      y + 3,
      10,
      14,
      bright ? Palette.lanternGlow : Palette.lantern,
    );
    for (var i = 0; i < 3; i++) {
      Px.rect(c, x + 1, y + 6 + i * 4, 12, 1, Palette.lanternDark); // costillas
    }
    Px.rect(c, x + 3, y + 18, 8, 2, Palette.ink); // base
    Px.rect(c, x + 6, y + 20, 2, 3, Palette.gold); // borla
  }
}
