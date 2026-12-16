import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/baccarat/baccarat.dart';
import 'package:card_table_engine/card_table_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carta cualquiera con esos puntos (0 = un 10).
PlayingCard pt(int p) => PlayingCard(
  value: p == 0 ? '10' : (p == 1 ? 'A' : '$p'),
  suit: Suit.spades,
);

BaccaratCoup coup(List<int> points) {
  var i = 0;
  return Baccarat.deal(() => pt(points[i++]));
}

void main() {
  test('puntos y totales', () {
    expect(Baccarat.point(PlayingCard.parse('As')), 1);
    expect(Baccarat.point(PlayingCard.parse('9h')), 9);
    for (final v in ['10s', 'Jd', 'Qc', 'Kh']) {
      expect(Baccarat.point(PlayingCard.parse(v)), 0);
    }
    expect(Baccarat.total(cards('7s 8d')), 5);
    expect(Baccarat.total(cards('9s Kd As')), 0);
  });

  test('regla de la tercera carta', () {
    // Natural: nadie pide.
    var c = coup([8, 0, 0, 5]); // J 8, B 5
    expect(c.natural, isTrue);
    expect([c.player.length, c.banker.length], [2, 2]);
    expect(c.winner, BaccaratSpot.jugador);

    // Jugador 6 se planta; banca 5 pide.
    c = coup([6, 2, 0, 3, 4]); // J 6, B 5 → pide un 4 → 9
    expect([c.player.length, c.banker.length], [2, 3]);
    expect(c.bankerTotal, 9);
    expect(c.winner, BaccaratSpot.banca);

    // Jugador 7 y banca 6: los dos se plantan.
    c = coup([7, 6, 0, 0]);
    expect([c.player.length, c.banker.length], [2, 2]);

    // Banca 3 no pide si la tercera del jugador es un 8.
    c = coup([2, 3, 0, 0, 8]);
    expect([c.player.length, c.banker.length], [3, 2]);
    // ...y pide con cualquier otra.
    c = coup([2, 3, 0, 0, 9, 1]);
    expect([c.player.length, c.banker.length], [3, 3]);

    // Tabla completa de la banca con tercera carta del jugador.
    final draws = {
      3: {0, 1, 2, 3, 4, 5, 6, 7, 9},
      4: {2, 3, 4, 5, 6, 7},
      5: {4, 5, 6, 7},
      6: {6, 7},
      7: <int>{},
    };
    for (final MapEntry(key: bank, value: set) in draws.entries) {
      for (var t = 0; t <= 9; t++) {
        expect(
          Baccarat.bankerDraws(bank, t),
          set.contains(t),
          reason: '$bank/$t',
        );
      }
    }
    for (var t = 0; t <= 9; t++) {
      for (var bank = 0; bank <= 2; bank++) {
        expect(Baccarat.bankerDraws(bank, t), isTrue);
      }
    }
  });

  test('pagos: banca con comisión del 5 %, empate 8 a 1 y devuelve', () {
    expect(
      Baccarat.payout(BaccaratSpot.jugador, 100, BaccaratSpot.jugador),
      200,
    );
    expect(Baccarat.payout(BaccaratSpot.banca, 100, BaccaratSpot.banca), 195);
    expect(Baccarat.payout(BaccaratSpot.banca, 20, BaccaratSpot.banca), 39);
    expect(Baccarat.payout(BaccaratSpot.empate, 20, BaccaratSpot.empate), 180);
    expect(
      Baccarat.payout(BaccaratSpot.jugador, 100, BaccaratSpot.empate),
      100,
    );
    expect(Baccarat.payout(BaccaratSpot.banca, 100, BaccaratSpot.empate), 100);
    expect(Baccarat.payout(BaccaratSpot.empate, 100, BaccaratSpot.banca), 0);
    expect(Baccarat.payout(BaccaratSpot.banca, 100, BaccaratSpot.jugador), 0);
    for (final c in BaccaratSession.chips) {
      expect(c * Baccarat.commissionPercent % 100, 0);
    }
  });

  test('RTP exacto con 8 barajas (todas las combinaciones de 6 cartas)', () {
    // Cartas por puntos en el sabot: 0 = 10, J, Q y K.
    final counts = [for (var p = 0; p <= 9; p++) (p == 0 ? 16 : 4) * 8];
    const n = 416;
    final probs = {for (final s in BaccaratSpot.values) s: 0.0};
    final seq = List<int>.filled(6, 0);
    void rec(int k, double w) {
      if (k == 6) {
        var i = 0;
        final c = Baccarat.deal(() => pt(seq[i++]));
        probs[c.winner] = probs[c.winner]! + w;
        return;
      }
      for (var p = 0; p <= 9; p++) {
        if (counts[p] == 0) continue;
        final pw = w * counts[p] / (n - k);
        counts[p]--;
        seq[k] = p;
        rec(k + 1, pw);
        counts[p]++;
      }
    }

    rec(0, 1);
    final b = probs[BaccaratSpot.banca]!;
    final p = probs[BaccaratSpot.jugador]!;
    final t = probs[BaccaratSpot.empate]!;
    expect(b + p + t, closeTo(1, 1e-9));
    expect(b, closeTo(0.458597, 1e-6));
    expect(p, closeTo(0.446247, 1e-6));
    expect(t, closeTo(0.095156, 1e-6));
    final rtpBanca = b * 1.95 + t;
    final rtpJugador = p * 2 + t;
    final rtpEmpate = t * 9;
    expect(rtpBanca, closeTo(0.98942, 1e-4));
    expect(rtpJugador, closeTo(0.98765, 1e-4));
    expect(rtpEmpate, closeTo(0.85641, 1e-4));
  });

  test('mesa: apuestas, cobro, apuestas que se quedan y sabot', () {
    final w = Wallet(MemoryStore(), testing: false);
    final s = BaccaratSession(w, random: Random(1));
    expect(s.deal(), isNull); // sin apuesta
    expect(s.place(BaccaratSpot.banca, 30), isFalse);
    expect(s.place(BaccaratSpot.banca, 1000), isTrue);
    expect(s.place(BaccaratSpot.jugador, 20), isFalse); // pasaría del saldo
    s.clear();
    expect(s.place(BaccaratSpot.banca, 100), isTrue);
    expect(s.place(BaccaratSpot.empate, 20), isTrue);
    final r = s.deal(
      deck: Deck.stacked(cards('2s 3d 4c 4h'), decks: 8, random: Random(2)),
    )!;
    // J 2+4 = 6, B 3+4 = 7: se plantan, gana la banca.
    expect(r.coup.winner, BaccaratSpot.banca);
    expect(r.payout, 195);
    expect(w.balance, 1000 - 120 + 195);
    expect(s.staked, 120); // las fichas siguen en la mesa
    expect(s.history, [BaccaratSpot.banca]);
  });

  test('simulación: el sabot se rebaraja y el RTP de la banca cuadra', () {
    final w = Wallet(MemoryStore(), testing: true);
    final s = BaccaratSession(w, random: Random(7));
    s.place(BaccaratSpot.banca, 100);
    const n = 200000;
    var paid = 0;
    var reshuffles = 0;
    for (var i = 0; i < n; i++) {
      if (w.balance < 1000) w.claimDaily();
      paid += s.deal()!.payout;
      if (s.shuffled) reshuffles++;
    }
    expect(reshuffles, greaterThan(n ~/ 90));
    final rtp = paid / (n * 100);
    expect(rtp, closeTo(0.9894, 0.008), reason: 'RTP $rtp');
  });
}
