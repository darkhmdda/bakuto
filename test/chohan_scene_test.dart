import 'dart:math';
import 'dart:ui';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/progress.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/chohan_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:bakuto/games/chohan/chohan.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'agitar, elegir con el dedo y destapar; el premio sale al final',
    (tester) async {
      // 720×1604 a dpr 2: escala ×3 del lienzo pixel, 1,5 px lógicos por píxel.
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
      late ChohanScene scene;
      game.router.pushRoute(
        flame.Route(() => scene = ChohanScene(random: Random(4))),
        name: 'chohan_test',
      );
      await wait(4);
      final counter = scene.children.whereType<ChipCounter>().single;
      Offset screen(double gx, double gy) => Offset(gx * 1.5, gy * 1.5 + 0.5);

      var wins = 0;
      for (var round = 0; round < 10; round++) {
        final before = wallet.balance;
        // Antes de agitar no se puede elegir.
        scene.choose(ChohanSide.han);
        if (round == 0) expect(scene.side, isNull);

        scene.press();
        expect(scene.phase, ChohanPhase.agitando);
        await wait(20);
        expect(scene.phase, ChohanPhase.apostando);

        // Un toque de verdad en la zona de CHO (izquierda) o HAN (derecha).
        final side = ChohanSide.values[round % 2];
        final gx = scene.x0 + (side == ChohanSide.cho ? 60 : 180);
        await tester.tapAt(screen(gx, scene.top + 300));
        await wait(1);
        expect(scene.side, side);

        scene.press();
        final r = scene.lastRound!;
        expect(r.side, side);
        expect(r.bet, 20);
        expect(wallet.balance, before - 20 + r.payout);
        expect(counter.hidden, r.payout);
        expect(scene.revealed, isFalse);
        await wait(12);
        expect(scene.phase, ChohanPhase.libre);
        expect(scene.revealed, isTrue);
        expect(counter.hidden, 0);
        if (r.won) {
          wins++;
          expect(r.payout, 39);
        }
      }
      expect(scene.chohan.rounds, 10);
      expect(wins, greaterThan(0));
      expect(wins, lessThan(10));
      // Cada ronda queda en las estadísticas.
      final st = game.progress.stats(GameId.chohan);
      expect(st.played, 10);
      expect(st.won, wins);
    },
  );
}
