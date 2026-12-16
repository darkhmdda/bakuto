import 'dart:math';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/slots_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:bakuto/games/slots/slot_machine.dart';
import 'package:bakuto/games/slots/video_slot.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('los rodillos paran en la tirada y el premio se ve al final', (
    tester,
  ) async {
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
    for (final five in [false, true]) {
      for (var seed = 0; seed < 15; seed++) {
        game.router.pushRoute(
          flame.Route(() => SlotsScene(random: Random(seed), fiveReels: five)),
          name: 'slots$five$seed',
        );
        await wait(3);
        final scene = game.router.children
            .expand((r) => r.children)
            .whereType<SlotsScene>()
            .last;
        final counter = scene.children.whereType<ChipCounter>().single;
        final before = wallet.balance;
        scene.spin(); // apuesta mínima: 10 fichas en las dos máquinas
        await wait(2);
        final SlotSpin result = five
            ? VideoSlotMachine(
                Wallet(MemoryStore()),
                random: Random(seed),
              ).spin(2)!
            : SlotMachine(
                Wallet(MemoryStore()),
                random: Random(seed),
              ).spin(10)!;
        final strips = five ? VideoSlotMachine.strips : SlotMachine.strips;
        // Mientras giran, el contador no adelanta el premio.
        expect(counter.hidden, result.win);
        await wait(90);
        expect(counter.hidden, 0);
        expect(wallet.balance, before - 10 + result.win);
        // Lo que se ve en las tres filas es exactamente el resultado.
        for (var i = 0; i < strips.length; i++) {
          for (var row = 0; row < 3; row++) {
            final expected =
                strips[i][(result.stops[i] + row - 1) % strips[i].length];
            final (sym, y) = scene.symbolAt(i, row);
            expect(sym, expected, reason: 'semilla $seed rodillo $i fila $row');
            expect(y, row * SlotsScene.cell);
          }
        }
        game.router.pop();
        await wait(2);
      }
    }
  });

  testWidgets('PARAR frena los rodillos enseguida y no lanza otra tirada', (
    tester,
  ) async {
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
    for (final five in [false, true]) {
      for (var seed = 0; seed < 10; seed++) {
        game.router.pushRoute(
          flame.Route(() => SlotsScene(random: Random(seed), fiveReels: five)),
          name: 'parar$five$seed',
        );
        await wait(3);
        final scene = game.router.children
            .expand((r) => r.children)
            .whereType<SlotsScene>()
            .last;
        scene.spin();
        await wait(3);
        scene.spin(); // PARAR
        scene.spin(); // un segundo toque no cambia nada
        // 4 escalones de 0,12 s + 0,35 s de frenada: para en menos de 1 s.
        var frames = 0;
        while (scene.spinning && frames < 40) {
          await wait(1);
          frames++;
        }
        expect(frames, lessThanOrEqualTo(20), reason: 'semilla $seed');
        final strips = five ? VideoSlotMachine.strips : SlotMachine.strips;
        final SlotSpin result = five
            ? VideoSlotMachine(
                Wallet(MemoryStore()),
                random: Random(seed),
              ).spin(2)!
            : SlotMachine(
                Wallet(MemoryStore()),
                random: Random(seed),
              ).spin(10)!;
        for (var i = 0; i < strips.length; i++) {
          final (sym, y) = scene.symbolAt(i, 1);
          expect(sym, strips[i][result.stops[i] % strips[i].length]);
          expect(y, SlotsScene.cell);
        }
        // Un toque tardío en PARAR, justo al parar, no gasta otra apuesta.
        final balance = wallet.balance;
        scene.spin();
        expect(scene.spinning, isFalse);
        expect(wallet.balance, balance);
        game.router.pop();
        await wait(2);
      }
    }
  });
}
