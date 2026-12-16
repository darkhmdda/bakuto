import 'dart:math';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/roulette_scene.dart';
import 'package:bakuto/game/ui/chip_counter.dart';
import 'package:bakuto/games/roulette/roulette.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('tapete: cada apuesta se toca donde se dibuja su ficha y la '
      'rueda enseña el número sorteado', (tester) async {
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
    late RouletteScene scene;
    game.router.pushRoute(
      flame.Route(() => scene = RouletteScene(random: Random(7))),
      name: 'roulette_test',
    );
    // Los fotogramas de la rueda se generan fuera del reloj falso.
    for (var i = 0; i < 20 && !scene.isLoaded; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await wait(2);
    }
    expect(scene.isLoaded, isTrue);

    // Todas las apuestas legales, en las dos variantes.
    for (final v in RouletteVariant.values) {
      final ids = legalBets(v).map((b) => b.id).toList();
      if (scene.variant != v) _switch(scene);
      expect(scene.variant, v);
      for (final id in ids) {
        expect(scene.betAt(scene.anchorOf(id)), id, reason: '${v.label} $id');
      }
      // Toques que no deben dar ninguna apuesta.
      expect(scene.betAt(Offset(scene.gridX + 200, scene.gridY + 30)), isNull);
    }
    _switch(scene);
    expect(scene.variant, RouletteVariant.european);

    // Una tirada: la rueda decide, el contador no adelanta el premio.
    final counter = scene.children.whereType<ChipCounter>().single;
    final before = wallet.balance;
    scene.bet('rojo');
    scene.chip = 50;
    scene.bet('pleno:17');
    expect(wallet.balance, before - 60);
    scene.spin();
    final spin = scene.last!;
    expect(counter.hidden, spin.returned);
    expect(scene.overlay.visible, isTrue);
    await wait(140);
    expect(scene.overlay.visible, isFalse);
    expect(counter.hidden, 0);
    expect(wallet.balance, before - 60 + spin.returned);
    expect(scene.table.history, [spin.pocket]);
    expect(scene.table.stakes, isEmpty);

    // Mientras gira, el tapete no acepta fichas.
    scene.table.repeat();
    scene.spin();
    final stake = wallet.balance;
    scene.bet('negro');
    expect(wallet.balance, stake);
    await wait(140);
  });
}

void _switch(RouletteScene scene) {
  final next = scene.variant == RouletteVariant.european
      ? RouletteVariant.american
      : RouletteVariant.european;
  scene.useVariant(next);
}
