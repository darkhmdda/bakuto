import 'dart:math';
import 'dart:ui';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/progress.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/keno_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:bakuto/games/keno/keno.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('marcar con el dedo, sortear bola a bola y cobrar al final', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1604);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final wallet = Wallet(store, testing: false);
    final game = BakutoGame(
      wallet: wallet,
      settings: Settings(store)..disclaimerAccepted = true,
    );
    await tester.pumpWidget(BakutoApp(game: game));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(5);
    late KenoScene scene;
    game.router.pushRoute(
      flame.Route(() => scene = KenoScene(random: Random(8))),
      name: 'keno_test',
    );
    await wait(4);
    final counter = scene.children.whereType<ChipCounter>().single;
    Offset screen(double gx, double gy) => Offset(gx * 1.5, gy * 1.5 + 0.5);
    Future<void> tapNumber(int n) async {
      final col = (n - 1) % KenoScene.cols;
      final row = (n - 1) ~/ KenoScene.cols;
      await tester.tapAt(
        screen(
          scene.gridX + col * KenoScene.cellW + 11,
          scene.gridY + row * KenoScene.cellH + 9,
        ),
      );
    }

    // Sin marcar no se juega.
    scene.press();
    expect(scene.round, isNull);

    for (final n in [1, 10, 45, 80, 33]) {
      await tapNumber(n);
    }
    await tapNumber(33); // desmarca
    await wait(1);
    expect(scene.keno.picks, {1, 10, 45, 80});

    var wins = 0;
    for (var round = 0; round < 15; round++) {
      final before = wallet.balance;
      scene.press();
      final r = scene.round!;
      expect(wallet.balance, before - 10 + r.win);
      expect(counter.hidden, r.win);
      expect(scene.phase, KenoPhase.sorteando);
      await wait(3);
      expect(scene.shownBalls, inExclusiveRange(0, Keno.draws));
      // Mientras salen bolas no se marca nada.
      await tapNumber(50);
      expect(scene.keno.picks.contains(50), isFalse);
      if (round == 0) {
        scene.press(); // MOSTRAR TODO
        expect(scene.shownBalls, Keno.draws);
      }
      await wait(60);
      expect(scene.phase, KenoPhase.fin);
      expect(scene.shownBalls, Keno.draws);
      expect(scene.shownHits, r.hits.length);
      expect(counter.hidden, 0);
      if (r.win > 0) wins++;
    }
    expect(wins, greaterThan(0));
    expect(game.progress.stats(GameId.keno).played, 15);
    // Recuperar la apuesta (2 de 4) no cuenta como ronda ganada.
    expect(game.progress.stats(GameId.keno).won, lessThanOrEqualTo(wins));

    // Tocar el tablero tras una partida limpia el resultado.
    await tapNumber(50);
    expect(scene.round, isNull);
    expect(scene.keno.picks.length, 5);
    scene.quickPick();
    expect(scene.keno.picks.length, 5);
    scene.clear();
    expect(scene.keno.picks, isEmpty);
    await wait(10); // deja vencer los temporizadores del último toque
  });
}
