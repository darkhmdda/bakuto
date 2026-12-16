import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/scratch/scratch_card.dart';
import 'package:bakuto/games/slots/slot_machine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tabla de premios: RTP 89,0 % exacto y ~45 % de boletos con premio', () {
    expect(ScratchGame.theoreticalRtp(), closeTo(0.89004, 1e-9));
    expect(ScratchGame.winChance(), closeTo(0.45445, 1e-9));
    final sum = ScratchGame.prizes.fold(0, (a, p) => a + p.weight);
    expect(sum, lessThan(ScratchGame.totalWeight));
  });

  test('cada boleto es coherente: un trío solo si hay premio', () {
    final g = ScratchGame(Wallet(MemoryStore()), random: Random(3));
    for (var i = 0; i < 20000; i++) {
      final t = g.draw(10);
      expect(t.cells, hasLength(9));
      final counts = {
        for (final s in SlotSymbol.values)
          s: t.cells.where((c) => c == s).length,
      };
      final triples = counts.entries.where((e) => e.value >= 3).toList();
      if (t.prize == null) {
        expect(triples, isEmpty);
        expect(t.win, 0);
      } else {
        expect(triples, hasLength(1));
        expect(triples.single.key, t.prize!.symbol);
        expect(triples.single.value, 3);
        expect(t.winningCells, hasLength(3));
        expect(t.win, 10 * t.prize!.multiplier);
      }
    }
  });

  test('comprar cobra el precio y paga el premio', () {
    final wallet = Wallet(MemoryStore());
    final g = ScratchGame(wallet, random: Random(8));
    expect(g.buy(15), isNull);
    final t = g.buy(50)!;
    expect(wallet.balance, 1000 - 50 + t.win);
    final poor = ScratchGame(
      Wallet(MemoryStore()..setInt('wallet.balance', 5)),
    );
    expect(poor.buy(10), isNull);
  });

  test('simulación de RTP', () {
    final wallet = Wallet(MemoryStore());
    final g = ScratchGame(wallet, random: Random(2026));
    const n = 400000;
    var paid = 0;
    var wins = 0;
    for (var i = 0; i < n; i++) {
      final t = g.draw(10);
      paid += t.win;
      if (t.win > 0) wins++;
    }
    expect(paid / (n * 10), closeTo(ScratchGame.theoreticalRtp(), 0.02));
    expect(wins / n, closeTo(ScratchGame.winChance(), 0.005));
  });
}
