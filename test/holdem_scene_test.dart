import 'dart:math';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/holdem_scene.dart';
import 'package:bakuto/games/holdem/holdem_session.dart';
import 'package:card_table_engine/card_table_engine.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('varias manos contra los bots con la calculadora; al salir las '
      'fichas vuelven', (tester) async {
    tester.view.physicalSize = const Size(720, 1604);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final wallet = Wallet(store, testing: true);
    final settings = Settings(store)
      ..disclaimerAccepted = true
      ..holdemCalc = true;
    final game = BakutoGame(wallet: wallet, settings: settings);
    await tester.pumpWidget(BakutoApp(game: game));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(5);
    late HoldemScene scene;
    game.router.pushRoute(
      flame.Route(
        () => scene = HoldemScene(
          random: Random(21),
          thinker: (sit, p, seed) async => PokerBotBrain(
            difficulty: BotDifficulty.easy,
            random: Random(seed),
          ).decide(sit, p),
          equity: (hole, board, opp) async =>
              PokerBotBrain(random: Random(1))
                  .estimateEquity(hole, board, opp, iterations: 80),
        ),
      ),
      name: 'holdem_test',
    );
    await wait(4);
    expect(scene.session, isNull);

    // Mesa baja: entras con 1.000 (todo tu saldo).
    wallet.claimDaily(); // 101.000
    scene.sit(HoldemStakes.baja);
    final s = scene.session!;
    expect(wallet.balance, 100000);
    expect(wallet.atTable, 1000);

    final rnd = Random(4);
    var hands = 0;
    var sawEquity = false;
    var raised = false;
    var rebuys = 0;
    while (hands < 6) {
      var guard = 0;
      while (!scene.handFinished) {
        expect(guard++, lessThan(1500), reason: 'la mano $hands no termina');
        if (scene.canAct) {
          if (scene.winChance != null) sawEquity = true;
          final r = rnd.nextDouble();
          if (r < 0.2 && s.canRaise(HoldemSession.you)) {
            scene.preset(0.5);
            scene.pressRaise();
            raised = true;
          } else {
            scene.pressCall();
          }
        }
        await wait(1);
      }
      hands++;
      expect(scene.message, isNotEmpty);
      expect(s.table.outcome, isNotNull);
      // Lo que tienes delante está apuntado en el monedero.
      expect(wallet.atTable, s.myStack);
      // Fichas en la mesa: 6 compras + recompras de los rivales.
      await wait(5);
      if (s.myStack == 0) {
        // RECOMPRAR: otras 100 ciegas del monedero.
        final before = wallet.balance;
        scene.nextHand();
        expect(wallet.balance, before - 1000);
        rebuys++;
        await wait(2);
        continue;
      }
      scene.nextHand();
      await wait(2);
    }
    expect(hands, greaterThan(2));
    expect(sawEquity, isTrue);
    expect(raised, isTrue);

    // VOLVER: te levantas con lo que tengas.
    final stack = s.myStack;
    final outside = wallet.balance;
    scene.leave();
    await wait(4);
    expect(wallet.balance, outside + stack);
    expect(outside, 100000 - 1000 * rebuys);
    expect(s.bought, 1000 * (1 + rebuys));
    expect(wallet.atTable, 0);
  });
}
