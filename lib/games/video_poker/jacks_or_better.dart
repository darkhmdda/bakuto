// Vídeo póker Jacks or Better 9/6.
//
// Evaluación de manos y analizador exacto de descartes portados de
// `murbar/jacks-or-better` (MIT, © 2020 Joel Bartlett); ver CREDITS.md.
import 'dart:math';

import '../../core/wallet.dart';

/// Cartas como enteros 0..51: `(valor - 2) * 4 + palo`, valor 2..14 (as alto)
/// y palo 0..3 (♥ ♦ ♣ ♠).
int cardId(int rank, int suit) => (rank - 2) * 4 + suit;
int rankOf(int id) => id ~/ 4 + 2;
int suitOf(int id) => id % 4;

const _rankLabels = {11: 'J', 12: 'Q', 13: 'K', 14: 'A'};
String rankLabel(int id) => _rankLabels[rankOf(id)] ?? '${rankOf(id)}';

/// Jugadas que pagan, de menor a mayor. [pays] es cuántas veces la apuesta
/// devuelve cada una (siempre se juega con las 5 monedas: la escalera real
/// paga 4.000 monedas de 5 = 800 veces la apuesta).
enum PokerHand {
  nada('NADA', 0),
  jotas('JOTAS O MÁS', 1),
  doblePareja('DOBLE PAREJA', 2),
  trio('TRÍO', 3),
  escalera('ESCALERA', 4),
  color('COLOR', 6),
  full('FULL', 9),
  poker('PÓKER', 25),
  escaleraColor('ESCALERA DE COLOR', 50),
  escaleraReal('ESCALERA REAL', 800);

  const PokerHand(this.label, this.pays);

  final String label;
  final int pays;
}

/// Evalúa cinco cartas sin reservar memoria: se usa millones de veces en el
/// analizador. [counts] es un búfer de 13 enteros que se reutiliza.
PokerHand evaluate(List<int> ids, [List<int>? counts]) {
  final c = counts ?? List<int>.filled(13, 0);
  for (var i = 0; i < 13; i++) {
    c[i] = 0;
  }
  var flush = true;
  var min = 14;
  var max = 2;
  final suit0 = ids[0] % 4;
  for (var i = 0; i < 5; i++) {
    final id = ids[i];
    final rank = id ~/ 4 + 2;
    c[rank - 2]++;
    if (rank < min) min = rank;
    if (rank > max) max = rank;
    if (id % 4 != suit0) flush = false;
  }
  var unique = 0;
  var largest = 0;
  var pairs = 0;
  for (var i = 0; i < 13; i++) {
    final n = c[i];
    if (n > 0) unique++;
    if (n > largest) largest = n;
    if (n == 2) pairs++;
  }
  final wheel =
      unique == 5 &&
      c[0] == 1 &&
      c[1] == 1 &&
      c[2] == 1 &&
      c[3] == 1 &&
      c[12] == 1;
  final straight = unique == 5 && (max - min == 4 || wheel);
  if (flush && straight) {
    return min == 10 ? PokerHand.escaleraReal : PokerHand.escaleraColor;
  }
  if (largest == 4) return PokerHand.poker;
  if (largest == 3 && pairs == 1) return PokerHand.full;
  if (flush) return PokerHand.color;
  if (straight) return PokerHand.escalera;
  if (largest == 3) return PokerHand.trio;
  if (pairs == 2) return PokerHand.doblePareja;
  if (pairs == 1 && (c[9] == 2 || c[10] == 2 || c[11] == 2 || c[12] == 2)) {
    return PokerHand.jotas;
  }
  return PokerHand.nada;
}

/// Valor esperado exacto de guardar unas cartas: [payTotal] es la suma de lo
/// que pagan (en veces la apuesta) todas las robadas posibles ([outcomes]).
class HoldValue {
  const HoldValue(this.mask, this.payTotal, this.outcomes);

  /// Bit i = guardar la carta i.
  final int mask;
  final int payTotal;
  final int outcomes;

  double get expected => payTotal / outcomes;

  /// Comparación exacta, sin redondeos: a/b > c/d  <=>  a·d > c·b.
  int compareTo(HoldValue o) =>
      (payTotal * o.outcomes).compareTo(o.payTotal * outcomes);
}

class HandAnalysis {
  const HandAnalysis(this.hand, this.holds, this.optimal, this.recommended);

  final List<int> hand;

  /// Los 32 descartes posibles, por máscara.
  final List<HoldValue> holds;

  /// Todas las máscaras con el mejor valor esperado (puede haber empates).
  final List<int> optimal;

  /// La que se recomienda entre las óptimas.
  final int recommended;

  bool isOptimal(int mask) => optimal.contains(mask);
  HoldValue get best => holds[recommended];
}

/// Prueba los 32 descartes contra todas las robadas posibles de las 47 cartas
/// que no se ven (las descartadas tampoco vuelven). Exacto: ~2,6 millones de
/// manos, así que en la app se calcula en otro isolate.
HandAnalysis analyzeHand(List<int> hand) {
  if (hand.length != 5) throw ArgumentError('Hacen falta cinco cartas');
  if (hand.toSet().length != 5 || hand.any((id) => id < 0 || id > 51)) {
    throw ArgumentError('Cartas no válidas');
  }
  final remaining = [
    for (var id = 0; id < 52; id++)
      if (!hand.contains(id)) id,
  ];
  final pays = [for (final h in PokerHand.values) h.pays];
  final counts = List<int>.filled(13, 0);
  final finalHand = List<int>.filled(5, 0);
  final holds = <HoldValue>[];
  for (var mask = 0; mask < 32; mask++) {
    var held = 0;
    for (var i = 0; i < 5; i++) {
      if (mask & (1 << i) != 0) finalHand[held++] = hand[i];
    }
    var total = 0;
    var outcomes = 0;
    final need = 5 - held;
    void draw(int start, int depth) {
      if (depth == need) {
        total += pays[evaluate(finalHand, counts).index];
        outcomes++;
        return;
      }
      for (var i = start; i <= remaining.length - (need - depth); i++) {
        finalHand[held + depth] = remaining[i];
        draw(i + 1, depth + 1);
      }
    }

    draw(0, 0);
    holds.add(HoldValue(mask, total, outcomes));
  }
  var best = holds[0];
  for (final h in holds) {
    if (h.compareTo(best) > 0) best = h;
  }
  final optimal = [
    for (final h in holds)
      if (h.compareTo(best) == 0) h.mask,
  ];
  int held(int mask) =>
      [for (var i = 0; i < 5; i++) mask >> i & 1].fold(0, (a, b) => a + b);
  // Desempate estable: más cartas guardadas y luego las cartas en sí, sin
  // depender del orden en que salieron.
  String signature(int mask) {
    final ids = [
      for (var i = 0; i < 5; i++)
        if (mask & (1 << i) != 0) hand[i],
    ]..sort();
    return ids.map((id) => '$id'.padLeft(2, '0')).join('-');
  }

  final recommended =
      ([...optimal]..sort((a, b) {
            final d = held(b) - held(a);
            return d != 0 ? d : signature(a).compareTo(signature(b));
          }))
          .first;
  return HandAnalysis(List.unmodifiable(hand), holds, optimal, recommended);
}

/// Explicación corta (en mayúsculas, para la fuente pixel) de un descarte.
/// Solo describe lo elegido: quien decide es el analizador.
String explainHold(List<int> hand, int mask) {
  final held = [
    for (var i = 0; i < 5; i++)
      if (mask & (1 << i) != 0) hand[i],
  ];
  if (held.isEmpty) return 'CAMBIAR LAS CINCO';
  final ranks = held.map(rankOf).toList();
  final unique = ranks.toSet();
  final suited = held.every((id) => suitOf(id) == suitOf(held[0]));
  final counts = [for (final r in unique) ranks.where((x) => x == r).length];
  final largest = counts.reduce(max);
  final runs = [
    [14, 2, 3, 4, 5],
    for (var lo = 2; lo <= 10; lo++) [for (var k = 0; k < 5; k++) lo + k],
  ];
  final straightDraw =
      unique.length == held.length &&
      runs.any((run) => ranks.every(run.contains));

  if (held.length == 5) {
    final h = evaluate(held);
    if (h != PokerHand.nada) return 'GUARDAR ${h.label}';
  }
  if (largest == 4) return 'GUARDAR EL PÓKER';
  if (held.length == 4 && counts.where((n) => n == 2).length == 2) {
    return 'GUARDAR LA DOBLE PAREJA';
  }
  if (held.length == 3 && largest == 3) return 'GUARDAR EL TRÍO';
  if (held.length == 2 && largest == 2) {
    return ranks[0] >= 11 ? 'GUARDAR LA PAREJA ALTA' : 'GUARDAR LA PAREJA BAJA';
  }
  if (suited &&
      unique.length == held.length &&
      ranks.every((r) => r >= 10) &&
      held.length >= 2 &&
      held.length <= 4) {
    return '${held.length} A ESCALERA REAL';
  }
  if (suited && straightDraw && held.length >= 3 && held.length <= 4) {
    return '${held.length} A ESCALERA DE COLOR';
  }
  if (suited && held.length == 4) return '4 A COLOR';
  if (straightDraw && held.length == 4) return '4 A ESCALERA';
  if (ranks.every((r) => r >= 11)) {
    return held.length == 1 ? 'GUARDAR UNA CARTA ALTA' : 'GUARDAR LAS ALTAS';
  }
  return 'GUARDAR ${held.map(rankLabel).join(' ')}';
}

enum PokerPhase { apuesta, descarte, resultado }

/// Una partida de vídeo póker unida al [Wallet]: baraja de 52 nueva en cada
/// mano, cinco cartas, se guardan las que se quiera y se cambian las demás.
class VideoPokerSession {
  VideoPokerSession(this.wallet, {Random? random})
    : _random = random ?? Random.secure();

  static const bets = [10, 20, 50, 100, 200, 500];

  /// RTP con juego óptimo de la tabla 9/6 con 5 monedas (referencia publicada;
  /// los tests comprueban la tabla y el analizador).
  static const theoreticalRtp = 0.9954;

  final Wallet wallet;
  final Random _random;

  PokerPhase phase = PokerPhase.apuesta;
  List<int> hand = const [];
  final List<bool> held = List.filled(5, false);
  List<int> _deck = const [];
  int bet = 0;

  /// Lo que salió al repartir (para el entrenador).
  List<int> dealt = const [];
  PokerHand result = PokerHand.nada;
  int win = 0;

  int get holdMask {
    var m = 0;
    for (var i = 0; i < 5; i++) {
      if (held[i]) m |= 1 << i;
    }
    return m;
  }

  /// Reparte cinco cartas cobrando [amount]. `false` si no alcanza el saldo.
  bool deal(int amount) {
    if (phase == PokerPhase.descarte) return false;
    if (!bets.contains(amount) || !wallet.tryBet(amount)) return false;
    bet = amount;
    _deck = [for (var i = 0; i < 52; i++) i];
    // Fisher-Yates con azar seguro.
    for (var i = _deck.length - 1; i > 0; i--) {
      final j = _random.nextInt(i + 1);
      final t = _deck[i];
      _deck[i] = _deck[j];
      _deck[j] = t;
    }
    hand = _deck.sublist(0, 5);
    _deck = _deck.sublist(5);
    dealt = List.unmodifiable(hand);
    held.fillRange(0, 5, false);
    win = 0;
    result = evaluate(hand);
    phase = PokerPhase.descarte;
    return true;
  }

  void toggle(int i) {
    if (phase == PokerPhase.descarte) held[i] = !held[i];
  }

  void hold(int mask) {
    for (var i = 0; i < 5; i++) {
      held[i] = mask & (1 << i) != 0;
    }
  }

  /// Cambia las cartas no guardadas por las siguientes de la baraja y paga.
  int draw() {
    if (phase != PokerPhase.descarte) return 0;
    var next = 0;
    hand = [for (var i = 0; i < 5; i++) held[i] ? hand[i] : _deck[next++]];
    result = evaluate(hand);
    win = result.pays * bet;
    wallet.credit(win);
    phase = PokerPhase.resultado;
    return win;
  }
}
