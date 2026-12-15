import 'package:bakuto/core/pixel.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PixelLayout.fit', () {
    test('1080×1920 (16:9) usa ×4 sin márgenes extra', () {
      final l = PixelLayout.fit(1080, 1920);
      expect((l.scale, l.width, l.height), (4, 270, 480));
      expect(l.safeTop, 0);
    });

    test('1080×2400 (20:9) crece en alto hasta 600', () {
      final l = PixelLayout.fit(1080, 2400);
      expect((l.scale, l.height), (4, 600));
      expect(l.safeTop, 60);
    });

    test('720×1600 usa ×2 y limita el alto', () {
      final l = PixelLayout.fit(720, 1600);
      expect((l.scale, l.height), (2, 600));
    });

    test('pantallas diminutas nunca bajan de ×1', () {
      final l = PixelLayout.fit(200, 300);
      expect((l.scale, l.height), (1, 480));
    });
  });

  test('formatChips separa miles con punto', () {
    expect(formatChips(0), '0');
    expect(formatChips(999), '999');
    expect(formatChips(1000), '1.000');
    expect(formatChips(1234567), '1.234.567');
  });
}
