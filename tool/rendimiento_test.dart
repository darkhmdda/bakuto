// Mide lo que cuesta pintar un fotograma de cada pantalla (sin Android).
// Uso: flutter test tool/rendimiento_test.dart  (imprime microsegundos por
// fotograma; sirve para comparar antes y después de un cambio).
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final route in [
    'lobby',
    'about',
    'blackjack',
    'slots',
    'roulette',
    'videopoker',
    'scratch',
    'holdem',
    'baccarat',
    'chohan',
  ]) {
    testWidgets('rendimiento $route', (tester) async {
      tester.view.physicalSize = const ui.Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      final store = MemoryStore();
      final game = BakutoGame(
        wallet: Wallet(store),
        settings: Settings(store)..disclaimerAccepted = true,
      );
      await tester.pumpWidget(BakutoApp(game: game));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (route != 'lobby') {
        if (route == 'about') {
          game.router.pushNamed('settings');
          await tester.pump(const Duration(milliseconds: 50));
        }
        game.router.pushNamed(route);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      const n = 300;
      final sw = Stopwatch()..start();
      for (var i = 0; i < n; i++) {
        final rec = ui.PictureRecorder();
        game.render(ui.Canvas(rec));
        rec.endRecording().dispose();
      }
      // ignore: avoid_print
      print(
        'RENDIMIENTO $route ${(sw.elapsedMicroseconds / n).toStringAsFixed(0)} us/frame',
      );
    });
  }
}
