import 'dart:io';

import 'package:bakuto/core/changelog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la nota más nueva es la versión de pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(kChangelog.first.version, version);
  });

  test('las versiones van de la más nueva a la más vieja, sin repetirse', () {
    List<int> parse(String v) => v.split('.').map(int.parse).toList();
    for (var i = 1; i < kChangelog.length; i++) {
      final a = parse(kChangelog[i - 1].version);
      final b = parse(kChangelog[i].version);
      final newer =
          a[0] > b[0] ||
          (a[0] == b[0] && (a[1] > b[1] || (a[1] == b[1] && a[2] > b[2])));
      expect(
        newer,
        isTrue,
        reason: '${kChangelog[i - 1].version} > ${kChangelog[i].version}',
      );
    }
  });

  test('el texto está en mayúsculas (la fuente pixel no tiene minúsculas)', () {
    for (final n in kChangelog) {
      for (final t in [n.title, n.date, ...n.items]) {
        expect(t, t.toUpperCase());
      }
    }
  });
}
