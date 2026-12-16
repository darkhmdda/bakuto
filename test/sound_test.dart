import 'dart:io';

import 'package:bakuto/core/sound.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('todos los efectos apuntan a archivos que existen', () {
    for (final sfx in Sfx.values) {
      for (final f in sfx.files) {
        expect(
          File('assets/audio/kenney_casino/$f').existsSync(),
          isTrue,
          reason: '${sfx.name}: falta $f',
        );
      }
    }
  });

  test('tocar muy rápido no amontona sonidos del mismo tipo', () {
    final gate = SfxGate();
    Duration ms(int n) => Duration(milliseconds: n);
    expect(gate.allow(Sfx.click, ms(0)), isTrue);
    expect(gate.allow(Sfx.click, ms(20)), isFalse);
    expect(gate.allow(Sfx.click, ms(59)), isFalse);
    // Otro efecto distinto sí puede sonar a la vez.
    expect(gate.allow(Sfx.diceThrow, ms(30)), isTrue);
    expect(gate.allow(Sfx.click, ms(60)), isTrue);
    // 50 toques en un segundo: suenan como mucho 17, no 50 en cola.
    var played = 0;
    for (var t = 1000; t < 2000; t += 20) {
      if (gate.allow(Sfx.chipsStack, ms(t))) played++;
    }
    expect(played, lessThanOrEqualTo(17));
  });
}
