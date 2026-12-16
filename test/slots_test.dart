import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/slots/slot_machine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const s = SlotSymbol.sake;
  const a = SlotSymbol.abanico;
  const f = SlotSymbol.farolillo;
  const k = SlotSymbol.koi;
  const d = SlotSymbol.daruma;
  const h = SlotSymbol.haku;

  test('cada rodillo tiene 32 posiciones con el reparto anunciado', () {
    const expected = {s: 10, a: 8, f: 6, k: 4, d: 3, h: 1};
    for (final strip in SlotMachine.strips) {
      expect(strip.length, 32);
      for (final MapEntry(key: sym, value: n) in expected.entries) {
        expect(strip.where((x) => x == sym).length, n, reason: sym.name);
      }
      for (var i = 0; i < strip.length; i++) {
        expect(strip[i], isNot(strip[(i + 1) % strip.length]));
      }
    }
  });

  test('tabla de pagos', () {
    int? pay(List<SlotSymbol> l) => SlotMachine.evaluate(l)?.multiplier;
    expect(pay([h, h, h]), 500);
    expect(pay([d, d, d]), 80);
    expect(pay([k, k, k]), 40);
    expect(pay([f, f, f]), 20);
    expect(pay([a, a, a]), 10);
    expect(pay([s, s, s]), 5);
    expect(pay([s, s, h]), 2);
    expect(pay([s, h, h]), 1);
    expect(pay([h, h, s]), isNull);
    expect(pay([a, s, s]), isNull);
    expect(pay([d, d, k]), isNull);
  });

  test('RTP teórico exacto ≈ 95 %', () {
    final rtp = SlotMachine.theoreticalRtp();
    // 10³·5 + 8³·10 + 6³·20 + 4³·40 + 3³·80 + 1·500 + 10·10·22·2 + 10·22·32
    // = 31.100 fichas devueltas por cada 32.768 apostadas.
    expect(rtp, closeTo(31100 / 32768, 1e-12));
    expect(rtp, closeTo(0.949, 0.001));
  });

  test('la simulación coincide con el RTP teórico (1.000.000 de tiradas)', () {
    final wallet = Wallet(MemoryStore());
    final m = SlotMachine(wallet, random: Random(5));
    var bet = 0;
    var won = 0;
    for (var i = 0; i < 1000000; i++) {
      if (wallet.balance < 10) wallet.credit(1000000);
      final r = m.spin(10)!;
      bet += r.bet;
      won += r.win;
    }
    expect(won / bet, closeTo(SlotMachine.theoreticalRtp(), 0.01));
  });

  test('las posiciones de cada rodillo salen con la misma probabilidad', () {
    final m = SlotMachine(Wallet(MemoryStore()), random: Random(9));
    final counts = List.generate(3, (_) => List.filled(32, 0));
    for (var i = 0; i < 64000; i++) {
      m.wallet.credit(10);
      final r = m.spin(10)!;
      for (var reel = 0; reel < 3; reel++) {
        counts[reel][r.stops[reel]]++;
      }
    }
    for (final reel in counts) {
      for (final n in reel) {
        expect(n, inInclusiveRange(1700, 2300)); // esperado: 2000
      }
    }
  });

  test('la tirada cobra la apuesta y paga el premio en el monedero', () {
    final wallet = Wallet(MemoryStore());
    final m = SlotMachine(wallet, random: Random(1));
    final r = m.spin(100)!;
    expect(wallet.balance, 1000 - 100 + r.win);
    expect(r.line, SlotMachine.lineAt(r.stops));
  });

  test('sin saldo no se tira', () {
    final wallet = Wallet(MemoryStore());
    final m = SlotMachine(wallet);
    expect(m.spin(1001), isNull);
    expect(m.spin(0), isNull);
    expect(wallet.balance, 1000);
  });
}
