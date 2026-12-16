import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/chohan/chohan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('par e impar salen 18 de 36 veces y el RTP exacto es 97,5 %', () {
    var cho = 0;
    var returned = 0;
    for (var a = 1; a <= 6; a++) {
      for (var b = 1; b <= 6; b++) {
        final roll = ChohanRoll(a, b);
        if (roll.side == ChohanSide.cho) cho++;
        returned += ChohanRound(ChohanSide.cho, 100, roll).payout;
      }
    }
    expect(cho, 18);
    expect(returned / (36 * 100), closeTo(0.975, 1e-12));
    expect(ChohanGame.theoreticalRtp, closeTo(0.975, 1e-12));
  });

  test('pagos: gana 1 a 1 menos el 5 % de lo ganado', () {
    const roll = ChohanRoll(3, 5); // 8: par
    final win = ChohanRound(ChohanSide.cho, 20, roll);
    expect(win.won, isTrue);
    expect(win.commission, 1);
    expect(win.payout, 39);
    expect(win.net, 19);
    final lose = ChohanRound(ChohanSide.han, 20, roll);
    expect(lose.payout, 0);
    expect(lose.net, -20);
    for (final b in ChohanGame.bets) {
      expect(b * ChohanGame.commissionPercent % 100, 0, reason: '$b');
    }
  });

  test(
    'sin agitar no se puede apostar; agitar dos veces no cambia los dados',
    () {
      final w = Wallet(MemoryStore(), testing: false);
      final g = ChohanGame(w, random: Random(1));
      expect(g.bet(ChohanSide.cho, 20), isNull);
      expect(w.balance, 1000);
      g.shake();
      final r1 = g.bet(ChohanSide.cho, 20)!;
      expect(g.shaken, isFalse);
      expect(w.balance, 1000 + r1.net);

      // Mismo azar: la segunda agitación no vuelve a tirar.
      final a = ChohanGame(Wallet(MemoryStore()), random: Random(9))
        ..shake()
        ..shake();
      final b = ChohanGame(Wallet(MemoryStore()), random: Random(9))..shake();
      final ra = a.bet(ChohanSide.han, 20)!.roll;
      final rb = b.bet(ChohanSide.han, 20)!.roll;
      expect([ra.a, ra.b], [rb.a, rb.b]);
    },
  );

  test('apuestas no válidas o sin saldo no hacen nada', () {
    final w = Wallet(MemoryStore(), testing: false);
    final g = ChohanGame(w, random: Random(2))..shake();
    expect(g.bet(ChohanSide.cho, 30), isNull);
    expect(g.bet(ChohanSide.cho, 2000), isNull);
    expect(w.balance, 1000);
    expect(g.shaken, isTrue);
  });

  test('historial de las últimas 12 tiradas y recuento', () {
    final w = Wallet(MemoryStore(), testing: true)..claimDaily();
    final g = ChohanGame(w, random: Random(3));
    for (var i = 0; i < 20; i++) {
      g.shake();
      g.bet(ChohanSide.values[i % 2], 20);
    }
    expect(g.history.length, ChohanGame.historyLength);
    expect(g.rounds, 20);
    expect(g.cho + g.han, 20);
  });

  test('simulación de RTP (400.000 rondas)', () {
    final w = Wallet(MemoryStore(), testing: true);
    final g = ChohanGame(w, random: Random(11));
    const n = 400000;
    var paid = 0;
    for (var i = 0; i < n; i++) {
      if (w.balance < 1000) w.claimDaily();
      g.shake();
      paid += g.bet(ChohanSide.values[i % 2], 20)!.payout;
    }
    final rtp = paid / (n * 20);
    // Desviación típica ≈ 0,975 / sqrt(n) ≈ 0,0015.
    expect(rtp, closeTo(0.975, 0.006), reason: 'RTP $rtp');
  });
}
