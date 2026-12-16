import 'dart:math';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/video_poker_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:bakuto/games/video_poker/jacks_or_better.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('mano completa con el entrenador: corrige el descarte y paga '
      'al destapar', (tester) async {
    tester.view.physicalSize = const Size(720, 1604);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final wallet = Wallet(store);
    final settings = Settings(store)..disclaimerAccepted = true;
    final game = BakutoGame(wallet: wallet, settings: settings);
    await tester.pumpWidget(BakutoApp(game: game));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(5);
    settings.pokerTrainer = true;
    late VideoPokerScene scene;
    game.router.pushRoute(
      flame.Route(
        () => scene = VideoPokerScene(
          random: Random(11),
          analyzer: (h) async => analyzeHand(h),
        ),
      ),
      name: 'vp_test',
    );
    await wait(4);
    final counter = scene.children.whereType<ChipCounter>().single;

    var hands = 0;
    var corrected = 0;
    for (var round = 0; round < 6; round++) {
      final before = wallet.balance;
      scene.press(); // reparte la apuesta mínima
      expect(wallet.balance, before - 10);
      final dealt = scene.session.hand;
      await wait(15); // destapa y analiza
      expect(scene.analysis, isNotNull);
      expect(scene.analysis!.hand, dealt);
      // Descarte malo a propósito: guardar solo la primera carta.
      scene.session.hold(1);
      scene.press();
      hands++;
      final a = scene.analysis!;
      if (a.isOptimal(1)) {
        expect(scene.reviewing, isFalse);
      } else {
        expect(scene.reviewing, isTrue);
        expect(scene.session.phase, PokerPhase.descarte); // espera
        scene.press(); // mientras revisa, el botón principal no hace nada
        expect(scene.session.phase, PokerPhase.descarte);
        if (round.isEven) {
          scene.correct(); // CORREGIR: cambia con el mejor descarte
          expect(scene.session.holdMask, a.recommended);
          corrected++;
        } else {
          scene.changeAnyway(); // CAMBIAR ASÍ
          expect(scene.session.holdMask, 1);
        }
      }
      expect(scene.session.phase, PokerPhase.resultado);
      final win = scene.session.win;
      expect(counter.hidden, win); // aún no se enseña
      await wait(20);
      expect(counter.hidden, 0);
      expect(wallet.balance, before - 10 + win);
      expect(win, evaluate(scene.session.hand).pays * 10);
    }
    expect(scene.trainerTotal, hands);
    expect(scene.trainerHits, lessThan(hands));
    expect(corrected, greaterThan(0));
  });
}
