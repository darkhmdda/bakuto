import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../ui/pixel_draw.dart';

/// Panel de madera con un título y líneas de texto (ya cortadas a mano:
/// en el ancho mínimo de 240 px caben unos 34 caracteres por línea).
class TextPanel extends PositionComponent {
  /// El alto se calcula a partir de las líneas: el texto nunca se sale.
  TextPanel({
    required this.title,
    required this.lines,
    super.position,
    required double width,
  }) : super(size: Vector2(width, heightFor(lines.length)));

  static double heightFor(int lines) => 38 + lines * lineHeight + 6;

  final String title;
  final List<String> lines;

  final _title = PixelFont.title(color: Palette.goldLight);
  final _body = PixelFont.body();
  static const lineHeight = 12.0;

  @override
  void render(Canvas canvas) {
    Px.box(
      canvas,
      0,
      0,
      size.x,
      size.y,
      fill: Palette.woodDark,
      highlight: Palette.wood,
    );
    Px.rect(canvas, 6, 28, size.x - 12, 1, Palette.wood);
    _title.render(
      canvas,
      title,
      Vector2(size.x / 2, 15),
      anchor: Anchor.center,
    );
    for (var i = 0; i < lines.length; i++) {
      _body.render(canvas, lines[i], Vector2(10, 38 + i * lineHeight));
    }
  }
}
