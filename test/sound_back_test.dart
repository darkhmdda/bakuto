import 'dart:ui';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/sound.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('salir de una mesa corta todos sus sonidos', (tester) async {
    tester.view.physicalSize = const Size(720, 1604);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final sounds = RecordingSoundPlayer();
    final game = BakutoGame(
      wallet: Wallet(store, testing: false),
      settings: Settings(store)..disclaimerAccepted = true,
      sounds: sounds,
    );
    await tester.pumpWidget(BakutoApp(game: game));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(5);
    game.router.pushNamed('slots');
    await wait(4);
    sounds.loop(Sfx.rodillos);
    expect(game.handleBack(), isTrue);
    await wait(4);
    expect(sounds.stopAllCalls, 1);
    expect(sounds.looping, isEmpty);
    expect(game.router.currentRoute.name, 'lobby');
  });

  test('un premio grande suena distinto de uno normal', () {
    final store = MemoryStore();
    final sounds = RecordingSoundPlayer();
    final game = BakutoGame(
      wallet: Wallet(store, testing: false),
      settings: Settings(store),
      sounds: sounds,
    );
    game.celebrate(0, 10);
    expect(sounds.played, isEmpty);
    game.celebrate(10, 10); // solo recupera la apuesta
    expect(sounds.played, [Sfx.chipsStack]);
    sounds.played.clear();
    game.celebrate(20, 10);
    expect(sounds.played, [Sfx.chipsStack, Sfx.premio]);
    sounds.played.clear();
    game.celebrate(100, 10);
    expect(sounds.played, [Sfx.chipsStack, Sfx.premioGordo, Sfx.monedas]);
  });
}
