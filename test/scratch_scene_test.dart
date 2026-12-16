import 'dart:math';
import 'dart:ui';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/scratch_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'rascar con el dedo descubre casillas y el premio sale al final',
    (tester) async {
      // 720×1604 a dpr 2: escala ×3 del lienzo pixel, 1,5 px lógicos por píxel.
      tester.view.physicalSize = const Size(720, 1604);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final store = MemoryStore();
      final wallet = Wallet(store);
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
      late ScratchScene scene;
      game.router.pushRoute(
        flame.Route(() => scene = ScratchScene(random: Random(5))),
        name: 'scratch_test',
      );
      await wait(4);
      final counter = scene.children.whereType<ChipCounter>().single;

      for (var round = 0; round < 8; round++) {
        final before = wallet.balance;
        scene.press(); // compra con el precio mínimo
        final t = scene.ticket!;
        expect(wallet.balance, before - 10 + t.win);
        expect(counter.hidden, t.win);
        expect(scene.open.any((o) => o), isFalse);

        if (round == 0) {
          // Un trazo de dedo de verdad por la fila de arriba.
          Offset screen(double gx, double gy) =>
              Offset(gx * 1.5, gy * 1.5 + 0.5);
          final y = scene.areaY + 28;
          for (final dy in [-12.0, -4.0, 4.0, 12.0, 20.0]) {
            await tester.dragFrom(
              screen(scene.areaX + 4, y + dy),
              const Offset(3 * 56 * 1.5 - 12, 0),
            );
            await wait(1);
          }
          expect(scene.open.sublist(0, 3), [true, true, true]);
          expect(scene.open.sublist(3), everyElement(isFalse));
          expect(counter.hidden, t.win); // aún quedan casillas
        }
        if (round.isEven) {
          // Rasca el resto fila a fila.
          for (var y = scene.areaY; y < scene.areaY + 168; y += 6) {
            scene.scratchLine(
              Offset(scene.areaX, y),
              Offset(scene.areaX + 168, y),
            );
          }
        } else {
          scene.press(); // DESCUBRIR TODO
        }
        expect(scene.finished, isTrue);
        expect(scene.mask.every((b) => b == 0), isTrue);
        expect(counter.hidden, 0);
        await wait(2);
      }
    },
  );
}
