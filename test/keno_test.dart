import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/keno/keno.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('probabilidades exactas: suman 1 y casan con valores conocidos', () {
    for (var s = 1; s <= 10; s++) {
      var total = 0.0;
      for (var h = 0; h <= s; h++) {
        total += Keno.probability(s, h);
      }
      expect(total, closeTo(1, 1e-12), reason: '$s');
    }
    expect(Keno.probability(1, 1), closeTo(0.25, 1e-12));
    // Acertar los 10 de 10: 1 entre 8.911.711.
    expect(1 / Keno.probability(10, 10), closeTo(8911711.18, 0.01));
  });

  test('RTP exacto de cada tabla entre el 87,5 % y el 91,7 %', () {
    const expected = {
      1: 0.875,
      2: 0.9019,
      3: 0.8880,
      4: 0.8884,
      5: 0.9015,
      6: 0.8999,
      7: 0.9175,
      8: 0.9049,
      9: 0.9172,
      10: 0.9162,
    };
    for (final MapEntry(key: s, value: rtp) in expected.entries) {
      expect(Keno.rtp(s), closeTo(rtp, 1e-4), reason: '$s marcados');
      expect(Keno.rtp(s), inInclusiveRange(0.875, 0.9175));
    }
  });

  test('pagos enteros para todas las apuestas', () {
    for (final bet in Keno.bets) {
      for (final t in Keno.paytable.values) {
        for (final m in t.values) {
          expect(bet * m % 10, 0, reason: 'apuesta $bet, pago $m');
        }
      }
    }
    expect(Keno.payout(1, 1, 10), 35);
    expect(Keno.payout(10, 0, 20), 80);
    expect(Keno.payout(5, 2, 100), 0);
  });

  test('marcar: hasta 10, desmarcar y al azar', () {
    final g = KenoGame(Wallet(MemoryStore()), random: Random(1));
    for (var n = 1; n <= 10; n++) {
      expect(g.toggle(n), isTrue);
    }
    expect(g.toggle(11), isFalse);
    expect(g.toggle(0), isFalse);
    expect(g.toggle(81), isFalse);
    expect(g.toggle(5), isTrue);
    expect(g.picks.length, 9);
    g.quickPick(7);
    expect(g.picks.length, 7);
    expect(g.picks.every((n) => n >= 1 && n <= 80), isTrue);
    g.clear();
    expect(g.play(10), isNull);
  });

  test('una partida: 20 bolas distintas, cobro y los marcados se quedan', () {
    final w = Wallet(MemoryStore(), testing: false);
    final g = KenoGame(w, random: Random(2))..quickPick(6);
    final r = g.play(20)!;
    expect(r.drawn.length, 20);
    expect(r.drawn.toSet().length, 20);
    expect(r.drawn.every((n) => n >= 1 && n <= 80), isTrue);
    expect(r.win, Keno.payout(6, r.hits.length, 20));
    expect(w.balance, 1000 - 20 + r.win);
    expect(g.picks.length, 6);
    expect(g.play(30), isNull);
  });

  test('simulación: coincide con el RTP exacto (300.000 partidas)', () {
    for (final spots in [4, 6]) {
      final w = Wallet(MemoryStore(), testing: true);
      final g = KenoGame(w, random: Random(5))..quickPick(spots);
      const n = 300000;
      var paid = 0;
      for (var i = 0; i < n; i++) {
        if (w.balance < 1000) w.claimDaily();
        paid += g.play(10)!.win;
      }
      final rtp = paid / (n * 10);
      // Tolerancia: 4 desviaciones típicas de la media, calculadas de la
      // tabla (los premios gordos meten mucha varianza).
      final m2 = Keno.paytable[spots]!.entries.fold(
        0.0,
        (a, e) => a + Keno.probability(spots, e.key) * pow(e.value / 10, 2),
      );
      final sd = sqrt(m2 - pow(Keno.rtp(spots), 2));
      expect(
        rtp,
        closeTo(Keno.rtp(spots), 4 * sd / sqrt(n)),
        reason: '$spots marcados: RTP $rtp',
      );
    }
  });
}
