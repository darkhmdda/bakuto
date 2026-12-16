import 'dart:ui';

import 'package:card_table_engine/card_table_engine.dart';
import 'package:flame/components.dart';

import '../../core/pixel.dart';
import 'pixel_draw.dart';

/// Naipes pixel de 24×34, legibles a 240 px de ancho.
abstract final class CardArt {
  static const double w = 24;
  static const double h = 34;

  static final TextPaint _red = PixelFont.body(color: Palette.lantern);
  static final TextPaint _black = PixelFont.body(color: Palette.ink);

  static bool isRed(Suit s) => s == Suit.hearts || s == Suit.diamonds;

  /// Dibuja una carta con la esquina superior izquierda en ([x], [y]).
  ///
  /// [width] permite el volteo: la carta se estrecha (escala en X, sin
  /// rotar) y en los fotogramas intermedios solo se ve el canto.
  static void draw(
    Canvas c,
    PlayingCard card,
    num x,
    num y, {
    required bool faceUp,
    double width = w,
  }) {
    final cw = width.roundToDouble().clamp(1.0, w);
    final cx = (x + (w - cw) / 2).roundToDouble();
    if (cw < w) {
      // Canto durante el volteo.
      Px.box(c, cx, y, cw, h, fill: faceUp ? Palette.paper : Palette.lantern);
      return;
    }
    if (faceUp) {
      _face(c, card, cx, y.toDouble());
    } else {
      back(c, cx, y.toDouble());
    }
  }

  static void _face(Canvas c, PlayingCard card, double x, double y) {
    Px.box(c, x, y, w, h, fill: Palette.paper, highlight: Palette.goldLight);
    final red = isRed(card.suit);
    final ink = red ? Palette.lantern : Palette.ink;
    final face = card.value == 'J' || card.value == 'Q' || card.value == 'K';
    if (face) {
      // Las figuras llevan un marco dorado interior.
      Px.rect(c, x + 7, y + 11, 15, 1, Palette.gold);
      Px.rect(c, x + 7, y + 30, 15, 1, Palette.gold);
      Px.rect(c, x + 7, y + 11, 1, 20, Palette.gold);
      Px.rect(c, x + 21, y + 11, 1, 20, Palette.gold);
    }
    (red ? _red : _black).render(c, card.value, Vector2(x + 3, y + 2));
    _bitmap(c, _small[card.suit]!, x + 3, y + 11, ink);
    _bitmap(c, _big[card.suit]!, x + 11, y + 17, ink);
  }

  /// Dorso: rojo farolillo con marco dorado y rombos.
  static void back(Canvas c, double x, double y) {
    Px.box(c, x, y, w, h, fill: Palette.lantern);
    Px.rect(c, x + 2, y + 2, w - 4, 1, Palette.gold);
    Px.rect(c, x + 2, y + h - 3, w - 4, 1, Palette.gold);
    Px.rect(c, x + 2, y + 2, 1, h - 4, Palette.gold);
    Px.rect(c, x + w - 3, y + 2, 1, h - 4, Palette.gold);
    for (var yy = 5; yy < h - 4; yy += 4) {
      for (var xx = 5 + ((yy ~/ 4).isOdd ? 2 : 0); xx < w - 4; xx += 4) {
        Px.rect(c, x + xx, y + yy, 1, 1, Palette.lanternDark);
      }
    }
    _bitmap(c, _big[Suit.diamonds]!, x + 8, y + 13, Palette.gold);
  }

  static void _bitmap(
    Canvas c,
    List<String> rows,
    double x,
    double y,
    Color color,
  ) {
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      var start = -1;
      for (var i = 0; i <= row.length; i++) {
        final on = i < row.length && row[i] == 'X';
        if (on && start < 0) start = i;
        if (!on && start >= 0) {
          Px.rect(c, x + start, y + r, i - start, 1, color);
          start = -1;
        }
      }
    }
  }

  static const Map<Suit, List<String>> _small = {
    Suit.hearts: ['.X.X.', 'XXXXX', 'XXXXX', '.XXX.', '..X..'],
    Suit.diamonds: ['..X..', '.XXX.', 'XXXXX', '.XXX.', '..X..'],
    Suit.clubs: ['.XXX.', '.XXX.', 'XXXXX', '..X..', '.XXX.'],
    Suit.spades: ['..X..', '.XXX.', 'XXXXX', '..X..', '.XXX.'],
  };

  static const Map<Suit, List<String>> _big = {
    Suit.hearts: [
      '.XX.XX.',
      'XXXXXXX',
      'XXXXXXX',
      'XXXXXXX',
      '.XXXXX.',
      '..XXX..',
      '...X...',
    ],
    Suit.diamonds: [
      '...X...',
      '..XXX..',
      '.XXXXX.',
      'XXXXXXX',
      '.XXXXX.',
      '..XXX..',
      '...X...',
    ],
    Suit.clubs: [
      '..XXX..',
      '..XXX..',
      'XXXXXXX',
      'XXXXXXX',
      'XX.X.XX',
      '...X...',
      '..XXX..',
    ],
    Suit.spades: [
      '...X...',
      '..XXX..',
      '.XXXXX.',
      'XXXXXXX',
      'XXXXXXX',
      '...X...',
      '..XXX..',
    ],
  };
}
