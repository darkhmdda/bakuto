import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/holdem/holdem_session.dart';
import 'package:card_table_engine/card_table_engine.dart';
import 'package:flutter_test/flutter_test.dart';

PlayingCard card(String s) {
  final suit = switch (s[s.length - 1]) {
    'H' => Suit.hearts,
    'D' => Suit.diamonds,
    'C' => Suit.clubs,
    _ => Suit.spades,
  };
  return PlayingCard(value: s.substring(0, s.length - 1), suit: suit);
}

void main() {
  test('sentarse cobra 100 ciegas y levantarse las devuelve', () {
    final wallet = Wallet(MemoryStore());
    final s = HoldemSession(wallet, random: Random(1));
    expect(s.sit(), isTrue);
    expect(wallet.balance, 0);
    expect(wallet.atTable, 1000);
    expect(s.myStack, 1000);
    expect(s.sit(), isFalse); // no alcanza para otra compra
    s.leave();
    expect(wallet.balance, 1000);
    expect(wallet.atTable, 0);
    final rich = Wallet(MemoryStore(), testing: true)..claimDaily();
    expect(
      HoldemSession(rich, stakes: HoldemStakes.alta).sit(),
      isTrue,
    ); // 20.000
  });

  test('simulación: no se crean ni se pierden fichas y se respeta la subida '
      'mínima', () {
    final wallet = Wallet(MemoryStore(), testing: true)..claimDaily();
    final rnd = Random(7);
    final s = HoldemSession(
      wallet,
      random: Random(42),
      difficulty: BotDifficulty.easy,
    );
    s.sit();
    var total = s.chipsOnTable;
    var raises = 0;
    for (var hand = 0; hand < 120; hand++) {
      if (s.myStack == 0) {
        // Recompra: más fichas a la mesa.
        s.me.chips += s.stakes.buyIn;
        total += s.stakes.buyIn;
      }
      s.startHand();
      total += s.rebought.length * s.stakes.buyIn;
      expect(s.chipsOnTable, total, reason: 'mano $hand al repartir');
      var guard = 0;
      while (!s.handOver) {
        expect(guard++, lessThan(200));
        final before = s.table.currentBet;
        final street = s.table.street;
        final id = s.turn!.id;
        final minTo = s.minRaiseTo;
        if (s.myTurn) {
          final r = rnd.nextDouble();
          if (r < 0.15 && s.table.toCall(HoldemSession.you) > 0) {
            s.fold();
          } else if (r < 0.35 && s.canRaise(HoldemSession.you)) {
            s.raiseTo(s.minRaiseTo + rnd.nextInt(3) * s.stakes.bigBlind);
          } else if (r < 0.37 && s.canRaise(HoldemSession.you)) {
            s.allIn();
          } else {
            s.call();
          }
        } else {
          s.botStep();
        }
        final a = s.lastAction[id];
        if (s.table.street == street &&
            s.table.currentBet > before &&
            a != null &&
            a.act == HoldemAct.sube) {
          raises++;
          expect(
            s.table.currentBet,
            greaterThanOrEqualTo(minTo),
            reason: 'subida de $id por debajo del mínimo',
          );
        }
        expect(s.chipsOnTable, total, reason: 'mano $hand');
      }
      // Al acabar: lo repartido es exactamente el bote.
      final out = s.table.outcome!;
      expect(out.payouts.values.fold(0, (a, b) => a + b), s.table.pot);
      expect(s.chipsOnTable, total);
      expect(wallet.atTable, s.myStack); // a salvo si se cierra la app
    }
    expect(raises, greaterThan(20));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('botes laterales: all-in a tres con montones distintos', () {
    final wallet = Wallet(MemoryStore());
    final s = HoldemSession(wallet, random: Random(3));
    s.sit();
    s.me.chips = 100;
    s.table.seat('KENJI').chips = 300;
    s.table.seat('IWAO').chips = 600;
    for (final id in ['HANA', 'RAIDEN', 'SORA']) {
      s.table.seat(id).sittingOut = true;
    }
    // Reparto desde la izquierda del botón (tú): KENJI, IWAO, TÚ, dos veces.
    s.startHand(
      deck: Deck.stacked([
        for (final c in [
          'KS',
          '7C',
          'AS',
          'KH',
          '2D',
          'AH',
          '3C',
          '8D',
          '9S',
          'JH',
          '4C',
        ])
          card(c),
      ]),
    );
    expect(s.myTurn, isTrue);
    s.allIn();
    while (!s.handOver) {
      s.table.allIn(s.turn!.id);
    }
    final out = s.table.outcome!;
    expect(out.byFold, isFalse);
    // Principal 3×100 para tus ases, lateral 2×200 para los reyes de KENJI y
    // los 300 que nadie igualó vuelven a IWAO.
    expect(out.payouts, {HoldemSession.you: 300, 'KENJI': 400, 'IWAO': 300});
    expect(s.myStack, 300);
    expect(kHandNames[out.hands[HoldemSession.you]!.rank], 'PAREJA');
  });

  test('levantarse a media mano: lo que está en el bote se pierde', () {
    final wallet = Wallet(MemoryStore());
    final s = HoldemSession(wallet, random: Random(5));
    s.sit();
    s.startHand();
    while (!s.myTurn && !s.handOver) {
      s.botStep();
    }
    if (s.myTurn) s.raiseTo(s.minRaiseTo);
    final inPot = s.me.committed;
    final stack = s.myStack;
    s.leave();
    expect(wallet.balance, stack);
    expect(stack + inPot, 1000);
    expect(wallet.atTable, 0);
  });
}
