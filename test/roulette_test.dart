import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/roulette/roulette.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final v in RouletteVariant.values) {
    group(v.label, () {
      test('la rueda tiene cada casilla una vez', () {
        expect(v.wheel.length, v.pockets);
        expect(v.wheel.toSet().length, v.pockets);
        expect(
          v.wheel.toSet().containsAll([for (var i = 0; i <= 36; i++) i]),
          isTrue,
        );
        // Rojo y negro se alternan en la rueda (los ceros aparte).
        for (var i = 0; i < v.pockets; i++) {
          final a = v.wheel[i], b = v.wheel[(i + 1) % v.pockets];
          if (!isGreen(a) && !isGreen(b)) expect(isRed(a), isNot(isRed(b)));
        }
      });

      test('todas las apuestas tienen el mismo RTP exacto', () {
        final t = RouletteTable(Wallet(MemoryStore()), variant: v);
        for (final b in t.bets.values) {
          expect(t.rtpOf(b), closeTo(36 / v.pockets, 1e-12), reason: b.id);
          expect(
            [1, 2, 3, 4, 6, 12, 18],
            contains(b.numbers.length),
            reason: b.id,
          );
        }
      });

      test(
        'la simulación coincide con el RTP (pleno y rojo, 400.000 tiradas)',
        () {
          final wallet = Wallet(MemoryStore());
          final t = RouletteTable(wallet, variant: v, random: Random(4));
          var bet = 0;
          var back = 0;
          for (var i = 0; i < 400000; i++) {
            if (wallet.balance < 100) wallet.credit(100000);
            t.place('rojo', 10);
            t.place('pleno:17', 10);
            final s = t.spin()!;
            bet += s.wagered;
            back += s.returned;
          }
          expect(back / bet, closeTo(36 / v.pockets, 0.01));
        },
      );

      test('cada casilla sale con la misma probabilidad', () {
        final wallet = Wallet(MemoryStore());
        final t = RouletteTable(wallet, variant: v, random: Random(8));
        final n = 38000;
        for (var i = 0; i < n; i++) {
          wallet.credit(10);
          t.place('rojo', 10);
          t.spin();
        }
        final stats = RouletteStats(t.history);
        for (final p in v.wheel) {
          expect(
            stats.counts[p],
            inInclusiveRange(n / v.pockets * 0.85, n / v.pockets * 1.15),
          );
        }
      });
    });
  }

  test('pagos del tapete', () {
    final wallet = Wallet(MemoryStore());
    final t = RouletteTable(wallet);
    t.place('pleno:17', 10);
    t.place('caballo:17-20', 10);
    t.place('calle:16', 10);
    t.place('cuadro:13', 10); // 13, 14, 16, 17
    t.place('seisena:13', 10);
    t.place('docena:2', 10);
    t.place('columna:2', 10);
    t.place('negro', 10);
    t.place('impar', 10);
    t.place('falta', 10);
    t.place('rojo', 10); // pierde
    expect(wallet.balance, 1000 - 110);
    final s = t.settle(17);
    // 17 es negro, impar y 1-18.
    expect(s.returned, 360 + 180 + 120 + 90 + 60 + 30 + 30 + 20 + 20 + 20);
    expect(s.winners.length, 10);
    expect(wallet.balance, 1000 - 110 + s.returned);
    expect(t.stakes, isEmpty);
    expect(t.history, [17]);
  });

  test('con el cero pierden las suertes sencillas', () {
    final wallet = Wallet(MemoryStore());
    final t = RouletteTable(wallet);
    for (final id in ['rojo', 'negro', 'par', 'impar', 'falta', 'pasa']) {
      t.place(id, 10);
    }
    t.place('pleno:0', 10);
    final s = t.settle(0);
    expect(s.returned, 360);
    expect(s.net, 360 - 70);
  });

  test('el doble cero solo existe en la americana', () {
    final eu = RouletteTable(Wallet(MemoryStore()));
    final us = RouletteTable(
      Wallet(MemoryStore()),
      variant: RouletteVariant.american,
    );
    expect(eu.bets.containsKey('pleno:37'), isFalse);
    expect(us.bets['pleno:37']!.label, 'PLENO 00');
    expect(us.bets.containsKey('cuadro:0'), isFalse);
    final s = (us..place('caballo:0-00', 10)).settle(kDoubleZero);
    expect(s.returned, 180);
  });

  test('deshacer, borrar y repetir devuelven y cobran bien', () {
    final wallet = Wallet(MemoryStore());
    final t = RouletteTable(wallet);
    t.place('rojo', 50);
    t.place('pleno:7', 10);
    expect(t.undo(), isTrue);
    expect(wallet.balance, 950);
    t.clear();
    expect(wallet.balance, 1000);
    expect(t.stakes, isEmpty);
    expect(t.spin(), isNull); // sin apuestas no se gira
    t.place('rojo', 100);
    t.settle(2); // negro: pierde
    expect(t.canRepeat, isTrue);
    expect(t.repeat(), isTrue);
    expect(t.stakes, {'rojo': 100});
    expect(wallet.balance, 800);
    expect(t.sessionNet, -100);
    expect(t.place('negro', 801), isFalse);
  });

  test('estadísticas de la sesión', () {
    final s = RouletteStats([1, 2, 0, 1, 36, 1, 2]);
    expect(s.spins, 7);
    expect(s.red, 4); // 1, 1, 36, 1
    expect(s.black, 2);
    expect(s.zero, 1);
    expect(s.even, 3);
    expect(s.odd, 3);
    expect(s.hot(), [1, 2]);
  });
}
