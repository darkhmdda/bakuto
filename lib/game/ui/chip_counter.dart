import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../bakuto_game.dart';
import 'pixel_draw.dart';

/// Contador de fichas: se actualiza solo cuando cambia el monedero.
class ChipCounter extends PositionComponent with HasGameReference<BakutoGame> {
  ChipCounter({super.position}) : super(size: Vector2(96, 15));

  late final TextPaint _text = PixelFont.body(color: Palette.goldLight);

  /// Fichas ya ganadas que aún no se enseñan (por ejemplo, mientras giran los
  /// rodillos), para no adelantar el resultado.
  int hidden = 0;

  @override
  void render(Canvas canvas) {
    Px.box(canvas, 0, 0, size.x, size.y, fill: Palette.woodDark);
    Px.coin(canvas, 4, 4);
    _text.render(
      canvas,
      formatChips(game.wallet.balance - hidden),
      Vector2(size.x - 5, 8),
      anchor: Anchor.centerRight,
    );
  }
}

/// 1234567 -> "1.234.567"
String formatChips(int value) {
  final s = value.abs().toString();
  final out = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write('.');
    out.write(s[i]);
  }
  return out.toString();
}
