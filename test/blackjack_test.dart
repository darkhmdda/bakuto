import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/blackjack/basic_strategy.dart';
import 'package:bakuto/games/blackjack/blackjack_session.dart';
import 'package:card_table_engine/card_table_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sesión con el sabot preparado: las primeras cartas salen en el orden de
/// [top] (reparto: jugador, crupier, jugador, crupier; luego lo que se pida).
BlackjackSession stacked(Wallet w, String top) {
  final s = BlackjackSession(w, random: Random(1));
  s.table.useShoe(Deck.stacked(cards(top), decks: 6, random: Random(2)));
  return s;
}

void dealAll(BlackjackSession s) {
  s.deal();
  while (s.dealNextCard() != null) {}
}

void dealerAll(BlackjackSession s) {
  while (s.dealerDraw() != null) {}
}

BlackjackHand hand(String c) => BlackjackHand(cards: cards(c), betAmount: 10);

void main() {
  late Wallet wallet;
  setUp(() => wallet = Wallet(MemoryStore()));

  group('reglas y monedero', () {
    test('la apuesta sale del monedero y una mano ganada paga 1:1', () {
      final s = stacked(wallet, '10h 9c Qd 7s');
      expect(s.placeBet(100), isTrue);
      expect(wallet.balance, 900);
      dealAll(s);
      s.stand();
      dealerAll(s); // 20 contra 16: el crupier pide
      expect(s.phase, BlackjackRoundPhase.settled);
      // El crupier tenía 16 y saca la siguiente carta del sabot: puede ganar
      // o pasarse, pero el monedero siempre cuadra con el resultado.
      expect(wallet.balance, 900 + s.result!.returned);
    });

    test('el crupier se planta en 17 y gana a 16', () {
      final s = stacked(wallet, '10h 10c 6d 7s');
      s.placeBet(100);
      dealAll(s);
      s.stand();
      expect(s.dealerDraw(), isNull); // 17: no pide
      expect(s.result!.outcome, BlackjackOutcome.lose);
      expect(wallet.balance, 900);
    });

    test('el crupier se planta también en 17 blando', () {
      final s = stacked(wallet, '10h 6c 8d As');
      s.placeBet(100);
      dealAll(s);
      s.stand();
      expect(s.dealerDraw(), isNull);
      expect(s.result!.outcome, BlackjackOutcome.win);
      expect(wallet.balance, 1100);
    });

    test('el blackjack paga 3:2', () {
      final s = stacked(wallet, 'Ah 9c Kd 7s');
      s.placeBet(100);
      dealAll(s);
      dealerAll(s);
      expect(s.result!.outcome, BlackjackOutcome.blackjack);
      expect(s.result!.returned, 250);
      expect(wallet.balance, 1150);
    });

    test('el pago 3:2 redondea hacia abajo', () {
      final s = stacked(wallet, 'Ah 9c Kd 7s');
      s.placeBet(25);
      dealAll(s);
      dealerAll(s);
      expect(s.result!.returned, 62);
    });

    test('pasarse de 21 pierde aunque el crupier también se pase', () {
      final s = stacked(wallet, '10h 6c 6d 10s 9c');
      s.placeBet(100);
      dealAll(s);
      s.hit(); // 25
      expect(s.hands.single.isBusted, isTrue);
      dealerAll(s);
      expect(s.result!.outcome, BlackjackOutcome.bust);
      expect(s.dealer.cards.length, 2); // no roba si no hace falta
      expect(wallet.balance, 900);
    });

    test('el as vale 11 o 1 según convenga', () {
      expect(hand('Ah 6c').handValue, 17);
      expect(hand('Ah 6c').isSoft, isTrue);
      expect(hand('Ah 6c 9d').handValue, 16);
      expect(hand('Ah 6c 9d').isSoft, isFalse);
      expect(hand('Ah Ac').handValue, 12);
      expect(hand('Ah Ac 9d').handValue, 21);
    });

    test('doblar duplica la apuesta y da una sola carta', () {
      final s = stacked(wallet, '6h 10c 5d 7s 10d');
      s.placeBet(100);
      dealAll(s);
      expect(s.canDouble, isTrue);
      s.doubleDown();
      expect(wallet.balance, 800);
      expect(s.hands.single.cards.length, 3);
      expect(s.hands.single.betAmount, 200);
      dealerAll(s); // 21 contra 17
      expect(s.result!.outcome, BlackjackOutcome.win);
      expect(wallet.balance, 1200);
    });

    test('no se puede doblar sin saldo', () {
      final s = stacked(wallet, '6h 10c 5d 7s');
      s.placeBet(600);
      dealAll(s);
      expect(s.canDouble, isFalse);
    });

    test('dividir crea dos manos con la misma apuesta', () {
      final s = stacked(wallet, '8h 10c 8d 9s 3c 10d 10h');
      s.placeBet(100);
      dealAll(s);
      expect(s.canSplit, isTrue);
      s.split();
      expect(wallet.balance, 800);
      expect(s.hands.length, 2);
      expect(s.hands.map((h) => h.betAmount), [100, 100]);
      expect(s.canSplit, isFalse); // solo se divide una vez
      s.stand(); // 8+3 = 11
      s.stand();
      dealerAll(s);
      expect(s.phase, BlackjackRoundPhase.settled);
      expect(wallet.balance, 800 + s.result!.returned);
    });

    test('21 tras dividir no es blackjack', () {
      final s = stacked(wallet, 'Ah 10c Ad 7s Kc Qh');
      s.placeBet(100);
      dealAll(s);
      s.split(); // A+K y A+Q: dos 21
      dealerAll(s);
      expect(s.hands.every((h) => !h.isBlackjack), isTrue);
      expect(s.result!.returned, 400); // 1:1 cada mano, no 3:2
    });

    test(
      'el seguro cuesta la mitad y paga 2:1 si el crupier tiene blackjack',
      () {
        final s = stacked(wallet, '10h Ac 9d Ks');
        s.placeBet(100);
        dealAll(s);
        expect(s.phase, BlackjackRoundPhase.insurance);
        expect(s.canInsure, isTrue);
        expect(s.insuranceCost, 50);
        s.insure(take: true);
        expect(s.phase, BlackjackRoundPhase.settled);
        expect(s.result!.outcome, BlackjackOutcome.insured);
        expect(wallet.balance, 1000); // pierde 100, el seguro devuelve 150
      },
    );

    test(
      'sin blackjack del crupier el seguro se pierde y se sigue jugando',
      () {
        final s = stacked(wallet, '10h Ac 9d 6s');
        s.placeBet(100);
        dealAll(s);
        s.insure(take: true);
        expect(wallet.balance, 850);
        expect(s.isPlayerTurn, isTrue);
      },
    );

    test('blackjack del crupier termina la ronda; blackjack contra blackjack empata', () {
      final s = stacked(wallet, 'Ah Kc Qd As');
      s.placeBet(100);
      dealAll(s);
      expect(s.canInsure, isFalse); // con blackjack propio no se ofrece
      expect(s.phase, BlackjackRoundPhase.settled);
      expect(s.result!.outcome, BlackjackOutcome.push);
      expect(wallet.balance, 1000);
    });

    test('cinco cartas sin pasarse no ganan solas (sin regla Charlie)', () {
      final s = stacked(wallet, '2h 10c 2d 10s 2c 2s 3h');
      s.placeBet(100);
      dealAll(s);
      s.hit();
      s.hit();
      s.hit(); // 2+2+2+2+3 = 11 con cinco cartas
      expect(s.isPlayerTurn, isTrue);
      s.stand();
      dealerAll(s);
      expect(s.result!.outcome, BlackjackOutcome.lose);
    });

    test('no deja apostar menos del mínimo ni más del saldo', () {
      final s = BlackjackSession(wallet);
      expect(s.placeBet(BlackjackSession.minBet - 1), isFalse);
      expect(s.placeBet(1001), isFalse);
      expect(wallet.balance, 1000);
    });

    test('tras liquidar se puede apostar otra ronda', () {
      final s = stacked(wallet, '10h 10c 6d 7s');
      s.placeBet(100);
      dealAll(s);
      s.stand();
      dealerAll(s);
      expect(s.canBet, isTrue);
      expect(s.placeBet(100), isTrue);
      expect(s.hands.single.cards, isEmpty);
      expect(wallet.balance, 800);
    });
  });

  group('estrategia básica', () {
    Jugada adv(
      String h,
      String up, {
      bool canDouble = true,
      bool canSplit = true,
    }) => BasicStrategy.advise(
      hand(h),
      PlayingCard.parse(up),
      canDouble: canDouble,
      canSplit: canSplit,
    );

    test('totales duros', () {
      expect(adv('10h 6c', '7d'), Jugada.pedir);
      expect(adv('10h 6c', '6d'), Jugada.plantarse);
      expect(adv('10h 2c', '3d'), Jugada.pedir);
      expect(adv('10h 2c', '4d'), Jugada.plantarse);
      expect(adv('6h 5c', '10d'), Jugada.doblar);
      expect(adv('6h 5c', 'Ad'), Jugada.pedir);
      expect(adv('6h 4c', 'Ad'), Jugada.pedir);
      expect(adv('5h 4c', '2d'), Jugada.pedir);
      expect(adv('10h 7c', 'Ad'), Jugada.plantarse);
    });

    test('totales blandos', () {
      expect(adv('Ah 7c', '2d'), Jugada.plantarse);
      expect(adv('Ah 7c', '4d'), Jugada.doblar);
      expect(adv('Ah 7c', '9d'), Jugada.pedir);
      expect(adv('Ah 6c', '3d'), Jugada.doblar);
      expect(adv('Ah 2c', '4d'), Jugada.pedir);
      expect(adv('Ah 8c', '6d'), Jugada.plantarse);
    });

    test('parejas', () {
      expect(adv('8h 8c', 'Ad'), Jugada.dividir);
      expect(adv('Ah Ac', '10d'), Jugada.dividir);
      expect(adv('10h 10c', '6d'), Jugada.plantarse);
      expect(adv('5h 5c', '6d'), Jugada.doblar);
      expect(adv('9h 9c', '7d'), Jugada.plantarse);
      expect(adv('9h 9c', '8d'), Jugada.dividir);
      expect(adv('4h 4c', '5d'), Jugada.dividir);
      expect(adv('4h 4c', '4d'), Jugada.pedir);
    });

    test('sin poder doblar o dividir da la alternativa', () {
      expect(adv('6h 5c', '6d', canDouble: false), Jugada.pedir);
      expect(adv('Ah 7c', '4d', canDouble: false), Jugada.plantarse);
      expect(adv('8h 8c', '10d', canSplit: false), Jugada.pedir);
      expect(adv('Ah Ac', '6d', canSplit: false), Jugada.pedir);
    });
  });

  test('simulación de RTP con estrategia básica (200.000 manos)', () {
    final rtp = simulateRtp(hands: 200000, seed: 7);
    // La teoría para estas reglas da ~99,5 %; el margen cubre la varianza.
    expect(rtp, inInclusiveRange(0.985, 1.005));
  });
}

/// Juega [hands] manos de 10 fichas con estrategia básica (sin seguro) y
/// devuelve el RTP respecto a la apuesta inicial: 1 + ganancia neta / apostado.
double simulateRtp({required int hands, int seed = 1}) {
  final wallet = Wallet(MemoryStore());
  final s = BlackjackSession(wallet, random: Random(seed));
  var wagered = 0;
  var net = 0;
  for (var i = 0; i < hands; i++) {
    if (wallet.balance < 1000) wallet.credit(1000000); // fichas sin límite
    s.placeBet(10);
    dealAll(s);
    if (s.phase == BlackjackRoundPhase.insurance) s.insure(take: false);
    while (s.isPlayerTurn) {
      final move = BasicStrategy.advise(
        s.currentHand!,
        s.dealer.cards.first,
        canDouble: s.canDouble,
        canSplit: s.canSplit,
      );
      switch (move) {
        case Jugada.pedir:
          s.hit();
        case Jugada.plantarse:
          s.stand();
        case Jugada.doblar:
          s.doubleDown();
        case Jugada.dividir:
          s.split();
      }
    }
    dealerAll(s);
    wagered += 10;
    net += s.result!.net;
  }
  return 1 + net / wagered;
}
