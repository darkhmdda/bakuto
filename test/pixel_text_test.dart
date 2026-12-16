import 'package:bakuto/game/ui/pixel_draw.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la caché de texto recuerda muchos textos y descarta el más viejo', () {
    final p = PixelFont.body();
    final first = p.toTextPainter('LÍNEA 0');
    for (var i = 1; i < 100; i++) {
      p.toTextPainter('LÍNEA $i');
    }
    // Con la caché de 10 de Flame este ya se habría vuelto a maquetar.
    expect(identical(p.toTextPainter('LÍNEA 0'), first), isTrue);
    expect(p.cached, 100);
    for (var i = 100; i < PixelTextPaint.capacity + 50; i++) {
      p.toTextPainter('LÍNEA $i');
    }
    expect(p.cached, PixelTextPaint.capacity);
    // 'LÍNEA 0' se usó hace poco: sigue; 'LÍNEA 1' fue de los primeros: fuera.
    expect(identical(p.toTextPainter('LÍNEA 0'), first), isTrue);
  });
}
