import 'dart:math';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/blackjack_scene.dart';
import 'package:bakuto/games/blackjack/basic_strategy.dart';
import 'package:card_table_engine/card_table_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('una ronda completa en la mesa actualiza el monedero', (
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
    Future<void> wait(int frames) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(5);
    game.router.pushNamed('blackjack');
    await wait(5);
    final scene = game.router.children
        .expand((r) => r.children)
        .whereType<BlackjackScene>()
        .single;

    // 10+Q = 20 contra 10+7 = 17: gana el jugador.
    scene.session.table.useShoe(
      Deck.stacked(cards('10h 10c Qd 7s'), decks: 6, random: Random(1)),
    );
    scene.startRound();
    await wait(60);
    expect(wallet.balance, 990);
    scene.play(Jugada.plantarse);
    await wait(60);
    expect(scene.session.result!.outcome, BlackjackOutcome.win);
    expect(wallet.balance, 1010);

    // Salir al vestíbulo y volver conserva la mesa.
    expect(game.handleBack(), isTrue);
    await wait(5);
    game.router.pushNamed('blackjack');
    await wait(5);
    expect(
      game.router.children
          .expand((r) => r.children)
          .whereType<BlackjackScene>()
          .single,
      same(scene),
    );
  });
}
