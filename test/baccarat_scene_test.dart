import 'dart:math';
import 'dart:ui';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/progress.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/baccarat_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:bakuto/games/baccarat/baccarat.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('apostar con el dedo, repartir carta a carta y cobrar al final', (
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
    late BaccaratScene scene;
    game.router.pushRoute(
      flame.Route(() => scene = BaccaratScene(random: Random(3))),
      name: 'baccarat_test',
    );
    await wait(4);
    final counter = scene.children.whereType<ChipCounter>().single;
    Offset screen(double gx, double gy) => Offset(gx * 1.5, gy * 1.5 + 0.5);

    // Sin apuesta no se reparte.
    scene.deal();
    expect(scene.round, isNull);

    // Toques de verdad: dos fichas a la banca y una al empate.
    final bancaX = scene.x0 + 4 + 2 * 79 + 37;
    final empateX = scene.x0 + 4 + 79 + 37;
    await tester.tapAt(screen(bancaX, scene.top + 310));
    await tester.tapAt(screen(bancaX, scene.top + 310));
    await tester.tapAt(screen(empateX, scene.top + 310));
    await wait(1);
    expect(scene.session.stakes[BaccaratSpot.banca], 40);
    expect(scene.session.stakes[BaccaratSpot.empate], 20);

    var outcomes = <BaccaratSpot>{};
    for (var round = 0; round < 12; round++) {
      final before = wallet.balance;
      scene.deal();
      final r = scene.round!;
      expect(r.staked, 60);
      expect(wallet.balance, before - 60 + r.payout);
      expect(counter.hidden, r.payout);
      expect(scene.phase, BaccaratPhase.repartiendo);
      // Mientras se reparte no se puede apostar.
      scene.tapSpot(BaccaratSpot.jugador);
      expect(scene.session.stakes[BaccaratSpot.jugador], 0);
      await wait(2);
      expect(scene.shownCards, lessThan(r.coup.dealOrder.length));
      // Hasta 6 cartas a 0,45 s y una pausa: menos de 3 s.
      await wait(62);
      expect(scene.phase, BaccaratPhase.fin);
      expect(scene.shownCards, r.coup.dealOrder.length);
      expect(counter.hidden, 0);
      outcomes.add(r.coup.winner);
    }
    expect(outcomes.length, greaterThan(1));
    expect(scene.session.history.length, 12);
    expect(game.progress.stats(GameId.baccarat).played, 12);
    expect(game.progress.stats(GameId.baccarat).wagered, 12 * 60);

    scene.clear();
    expect(scene.session.staked, 0);
  });
}
