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
}
