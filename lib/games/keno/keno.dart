import 'dart:math';

import '../../core/wallet.dart';

/// Una partida de keno jugada.
class KenoRound {
  KenoRound(this.picks, this.drawn, this.bet);

  /// Números marcados (1–80).
  final Set<int> picks;

  /// Las 20 bolas, en el orden en que salen.
  final List<int> drawn;
  final int bet;

  Set<int> get hits => picks.intersection(drawn.toSet());
  int get win => Keno.payout(picks.length, hits.length, bet);
}

/// Keno: se marcan de 1 a 10 números del 1 al 80, salen 20 bolas y se cobra
/// según cuántos se acierten.
///
/// El pago depende de cuántos números marques; todas las tablas devuelven
/// entre el 87,5 % y el 91,7 % (calculado de forma exacta en los tests).
abstract final class Keno {
  static const numbers = 80;
  static const draws = 20;
  static const maxPicks = 10;

  /// Apuestas: todas pares, para que los pagos de ×3,5 o ×2,5 sean enteros.
  static const bets = [10, 20, 50, 100, 200, 500];

  /// Tabla de pagos en DÉCIMAS de la apuesta: marcados → aciertos → pago.
  /// (35 = ×3,5.)
  static const Map<int, Map<int, int>> paytable = {
    1: {1: 35},
    2: {2: 150},
    3: {2: 20, 3: 440},
    4: {2: 10, 3: 50, 4: 1500},
    5: {3: 20, 4: 180, 5: 8000},
    6: {3: 10, 4: 80, 5: 1000, 6: 18000},
    7: {3: 10, 4: 25, 5: 200, 6: 4000, 7: 60000},
    8: {4: 20, 5: 110, 6: 900, 7: 15000, 8: 200000},
    9: {4: 10, 5: 50, 6: 450, 7: 3500, 8: 45000, 9: 400000},
    10: {0: 40, 5: 20, 6: 200, 7: 1400, 8: 10000, 9: 50000, 10: 800000},
  };

  /// Lo que se cobra (apuesta incluida) con [spots] marcados y [hits]
  /// aciertos.
  static int payout(int spots, int hits, int bet) =>
      bet * (paytable[spots]?[hits] ?? 0) ~/ 10;

  static double _choose(int n, int k) {
    if (k < 0 || k > n) return 0;
    var r = 1.0;
    for (var i = 0; i < k; i++) {
      r = r * (n - i) / (i + 1);
    }
    return r;
  }

  /// Probabilidad exacta de acertar [hits] marcando [spots] (hipergeométrica).
  static double probability(int spots, int hits) =>
      _choose(spots, hits) *
      _choose(numbers - spots, draws - hits) /
      _choose(numbers, draws);

  /// RTP exacto de la tabla para [spots] marcados.
  static double rtp(int spots) => paytable[spots]!.entries.fold(
    0.0,
    (a, e) => a + probability(spots, e.key) * e.value / 10,
  );

  /// Probabilidad de cobrar algo con [spots] marcados.
  static double winChance(int spots) =>
      paytable[spots]!.keys.fold(0.0, (a, h) => a + probability(spots, h));
}

/// La mesa de keno: los números marcados se quedan para la siguiente partida.
class KenoGame {
  KenoGame(this.wallet, {Random? random}) : _random = random ?? Random.secure();

  final Wallet wallet;
  final Random _random;

  final Set<int> picks = {};

  int rounds = 0;

  /// Marca o desmarca [n]. `false` si ya hay 10 marcados.
  bool toggle(int n) {
    if (n < 1 || n > Keno.numbers) return false;
    if (picks.remove(n)) return true;
    if (picks.length >= Keno.maxPicks) return false;
    picks.add(n);
    return true;
  }

  void clear() => picks.clear();

  /// Marca [count] números al azar (borra los de antes).
  void quickPick(int count) {
    picks
      ..clear()
      ..addAll(_sample(count.clamp(1, Keno.maxPicks)));
  }

  List<int> _sample(int k) {
    final pool = [for (var i = 1; i <= Keno.numbers; i++) i]..shuffle(_random);
    return pool.take(k).toList();
  }

  /// Juega con los números marcados. Cobra la apuesta y paga en el acto.
  /// `null` si no hay números, la apuesta no vale o no alcanza el saldo.
  KenoRound? play(int bet) {
    if (picks.isEmpty || !Keno.bets.contains(bet) || !wallet.tryBet(bet)) {
      return null;
    }
    final round = KenoRound(Set.of(picks), _sample(Keno.draws), bet);
    wallet.credit(round.win);
    rounds++;
    return round;
  }
}
