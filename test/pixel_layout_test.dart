import 'package:bakuto/core/pixel.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PixelLayout.fit', () {
    test('720×1604 (HD+) usa ×3 y llena la pantalla', () {
      final l = PixelLayout.fit(720, 1604);
      expect((l.scale, l.width, l.height), (3, 240, 534));
      expect(l.safeTop, 27);
    });

    test('1080×1920 (16:9) usa ×4 con 270 de ancho', () {
      final l = PixelLayout.fit(1080, 1920);
      expect((l.scale, l.width, l.height), (4, 270, 480));
      expect(l.safeTop, 0);
    });

    test('1080×2400 (20:9) usa ×4 y crece en alto', () {
      final l = PixelLayout.fit(1080, 2400);
      expect((l.scale, l.width, l.height), (4, 270, 600));
      expect(l.safeTop, 60);
    });

    test('1440×3200 (QHD+) usa ×6', () {
      final l = PixelLayout.fit(1440, 3200);
      expect((l.scale, l.width, l.height), (6, 240, 533));
    });

    test('una tablet no pasa del tamaño máximo', () {
      final l = PixelLayout.fit(1600, 2560);
      expect(l.width, lessThanOrEqualTo(kMaxWidth));
      expect(l.height, lessThanOrEqualTo(kMaxHeight));
      expect(l.width * l.scale, lessThanOrEqualTo(1600));
      expect(l.height * l.scale, lessThanOrEqualTo(2560));
    });

    test('pantallas diminutas nunca bajan de ×1 ni de la zona segura', () {
      final l = PixelLayout.fit(200, 300);
      expect((l.scale, l.width, l.height), (1, 240, 480));
    });
  });

  test('formatChips separa miles con punto', () {
    expect(formatChips(0), '0');
    expect(formatChips(999), '999');
    expect(formatChips(1000), '1.000');
    expect(formatChips(1234567), '1.234.567');
  });
}
