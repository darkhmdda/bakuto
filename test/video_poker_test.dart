import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/video_poker/jacks_or_better.dart';
import 'package:flutter_test/flutter_test.dart';

/// "10H" -> id. Palos: H ♥, D ♦, C ♣, S ♠.
int c(String s) {
  final rank = switch (s.substring(0, s.length - 1)) {
    'A' => 14,
    'K' => 13,
    'Q' => 12,
    'J' => 11,
    final n => int.parse(n),
  };
  return cardId(rank, 'HDCS'.indexOf(s[s.length - 1]));
}

List<int> hand(String s) => s.split(' ').map(c).toList();

int bits(int mask) =>
    [for (var i = 0; i < 5; i++) mask >> i & 1].reduce((a, b) => a + b);

int choose(int n, int k) {
  var r = 1;
  for (var i = 1; i <= k; i++) {
    r = r * (n - k + i) ~/ i;
  }
  return r;
}

/// Estrategia simple publicada para 9/6 (~99,46 % de RTP): se usa para
/// simular partidas rápido sin el analizador exacto.
int simpleStrategy(List<int> h) {
  final made = evaluate(h);
  if (made.index >= PokerHand.escalera.index && made != PokerHand.poker) {
    return 31;
  }
  var best = 0;
  var bestRank = 99;
  for (var mask = 0; mask < 32; mask++) {
    final held = [
      for (var i = 0; i < 5; i++)
        if (mask & (1 << i) != 0) h[i],
    ];
    final r = _rule(held);
    if (r < bestRank) {
      bestRank = r;
      best = mask;
    }
  }
  return best;
}

int _rule(List<int> held) {
  final n = held.length;
  if (n == 0) return 16;
  final ranks = held.map(rankOf).toList()..sort();
  final unique = ranks.toSet();
  final suited = held.every((id) => suitOf(id) == suitOf(held[0]));
  final counts = {for (final r in unique) r: ranks.where((x) => x == r).length};
  final distinct = unique.length == n;
  bool inRun(int span) {
    // Cabe en una escalera de 5 (con el as bajo también).
    final hi = ranks.last, lo = ranks.first;
    if (distinct && hi - lo < span) return true;
    final low = ranks.map((r) => r == 14 ? 1 : r).toList()..sort();
    return distinct && low.last - low.first < span;
  }

  final high = ranks.every((r) => r >= 11);
  if (n == 4 && counts.values.contains(4)) return 1;
  if (n == 4 && suited && distinct && ranks.first >= 10) return 2;
  if (n == 3 && counts.values.contains(3)) return 3;
  if (n == 4 && counts.values.where((v) => v == 2).length == 2) return 4;
  if (n == 4 && suited && inRun(5)) return 5;
  if (n == 2 && counts.values.contains(2) && ranks.first >= 11) return 6;
  if (n == 3 && suited && distinct && ranks.first >= 10) return 7;
  if (n == 4 && suited) return 8;
  if (n == 2 && counts.values.contains(2)) return 9;
  if (n == 4 &&
      distinct &&
      ranks.last - ranks.first == 3 &&
      ranks.last < 14 &&
      ranks.first > 2) {
    return 10;
  }
  if (n == 2 && suited && high && distinct) return 11;
  if (n == 3 && suited && inRun(5)) return 12;
  if (n == 2 && high && distinct) return 13;
  if (n == 2 &&
      suited &&
      ranks.first == 10 &&
      ranks.last >= 11 &&
      ranks.last <= 13) {
    return 14;
  }
  if (n == 1 && high) return 15;
  return 99;
}

void main() {
  test('clasifica todas las jugadas', () {
    const cases = {
      '8S QD 4H AH 7C': PokerHand.nada,
      '8S JD 4H QH 8C': PokerHand.nada, // pareja baja no paga
      '8S QD 4H QH 7C': PokerHand.jotas,
      '8S 8D 4H QH 4C': PokerHand.doblePareja,
      '8S 8D 4H QH 8C': PokerHand.trio,
      '8S 10D 9H 7H JC': PokerHand.escalera,
      'AS 2D 4H 3H 5C': PokerHand.escalera,
      '8S 4S JS QS 9S': PokerHand.color,
      '8S 8D 8H QH QC': PokerHand.full,
      '8S 8D 4H 8H 8C': PokerHand.poker,
      '8D 10D 9D 7D JD': PokerHand.escaleraColor,
      'AD 2D 4D 3D 5D': PokerHand.escaleraColor,
      '10S AS QS JS KS': PokerHand.escaleraReal,
      'QS KS AS 2S 3S': PokerHand.color, // no hay escalera que dé la vuelta
    };
    for (final MapEntry(key: h, value: expected) in cases.entries) {
      expect(evaluate(hand(h)), expected, reason: h);
    }
    expect(
      [for (final h in PokerHand.values) h.pays],
      [0, 1, 2, 3, 4, 6, 9, 25, 50, 800],
    );
  });

  test('4 a escalera real: analiza los 32 descartes con todas las robadas', () {
    final h = hand('10H JH QH KH 10C');
    final a = analyzeHand(h);
    expect(a.holds, hasLength(32));
    expect(a.recommended, 15);
    expect(explainHold(h, a.recommended), '4 A ESCALERA REAL');
    for (final hv in a.holds) {
      expect(hv.outcomes, choose(47, 5 - bits(hv.mask)));
    }
    // Comprobación independiente de la robada de una carta.
    var total = 0;
    for (var id = 0; id < 52; id++) {
      if (h.contains(id)) continue;
      total += evaluate([...h.sublist(0, 4), id]).pays;
    }
    expect(a.holds[15].payTotal, total);
    // Real 800 + color 7×6 + escalera de color 50 + escaleras 6×4 + jotas 9.
    expect(total, 800 + 125);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('el mejor descarte no depende del orden de las cartas', () {
    for (final h in [hand('AC QD JH 7S 2C'), hand('2C JH AC 7S QD')]) {
      final a = analyzeHand(h);
      // Valor exacto conocido de guardar J y Q de distinto palo.
      expect(a.best.payTotal * 16215, 8095 * a.best.outcomes);
      final kept = [
        for (var i = 0; i < 5; i++)
          if (a.recommended & (1 << i) != 0) rankLabel(h[i]),
      ]..sort();
      expect(kept, ['J', 'Q']);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('reconoce empates entre descartes óptimos', () {
    final h = hand('AC AD AH AS 2C');
    final a = analyzeHand(h);
    expect(a.optimal, [15, 31]);
    expect(a.recommended, 31);
    expect(a.isOptimal(15), isTrue);
    expect(explainHold(h, 31), 'GUARDAR PÓKER');
    expect(() => analyzeHand(hand('AC AC 2D 3D 4D')), throwsArgumentError);
    expect(() => analyzeHand(hand('AC')), throwsArgumentError);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('la partida cobra, cambia solo las no guardadas y paga la tabla', () {
    final wallet = Wallet(MemoryStore());
    final s = VideoPokerSession(wallet, random: Random(4));
    expect(s.deal(15), isFalse); // apuesta no permitida
    expect(s.deal(50), isTrue);
    expect(wallet.balance, 950);
    expect(s.hand.toSet(), hasLength(5));
    expect(s.deal(50), isFalse); // no se reparte otra a medias
    s.toggle(0);
    s.toggle(3);
    final kept = [s.hand[0], s.hand[3]];
    final dealt = s.hand;
    final win = s.draw();
    expect(s.hand[0], kept[0]);
    expect(s.hand[3], kept[1]);
    for (final i in [1, 2, 4]) {
      expect(dealt, isNot(contains(s.hand[i]))); // las cambiadas no vuelven
    }
    expect(s.hand.toSet(), hasLength(5));
    expect(win, evaluate(s.hand).pays * 50);
    expect(wallet.balance, 950 + win);
    expect(s.phase, PokerPhase.resultado);
  });

  test('el reparto es uniforme', () {
    final s = VideoPokerSession(
      Wallet(MemoryStore(), testing: true),
      random: Random(1),
    );
    final seen = List.filled(52, 0);
    for (var i = 0; i < 20000; i++) {
      if (s.phase == PokerPhase.descarte) s.draw();
      s.wallet.credit(10);
      s.deal(10);
      for (final id in s.hand) {
        seen[id]++;
      }
    }
    // 100.000 cartas: ~1.923 de cada una.
    for (final n in seen) {
      expect(n, inInclusiveRange(1750, 2100));
    }
  });

  test('simulación de RTP con la estrategia simple (~99,4 %)', () {
    final wallet = Wallet(MemoryStore());
    final s = VideoPokerSession(wallet, random: Random(2026));
    const hands = 300000;
    var paid = 0;
    final freq = List.filled(PokerHand.values.length, 0);
    for (var i = 0; i < hands; i++) {
      wallet.credit(10);
      s.deal(10);
      s.hold(simpleStrategy(s.hand));
      paid += s.draw();
      freq[s.result.index]++;
    }
    final rtp = paid / (hands * 10);
    // Error típico ~1 % con 300.000 manos (pesan mucho las escaleras reales).
    expect(rtp, inInclusiveRange(0.97, 1.02), reason: 'RTP $rtp');
    // Frecuencias conocidas con buen juego: jotas o más ~21 %, doble pareja ~13 %.
    expect(freq[PokerHand.jotas.index] / hands, closeTo(0.215, 0.01));
    expect(freq[PokerHand.doblePareja.index] / hands, closeTo(0.129, 0.01));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('el descarte óptimo nunca vale menos que la estrategia simple', () {
    final rnd = Random(9);
    for (var k = 0; k < 6; k++) {
      final deck = [for (var i = 0; i < 52; i++) i]..shuffle(rnd);
      final h = deck.sublist(0, 5);
      final a = analyzeHand(h);
      final simple = a.holds[simpleStrategy(h)];
      expect(a.best.compareTo(simple), greaterThanOrEqualTo(0));
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
