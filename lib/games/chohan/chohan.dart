import 'dart:math';

import '../../core/wallet.dart';

/// Las dos apuestas del chō-han: la suma de los dos dados es par (丁, chō)
/// o impar (半, han).
enum ChohanSide {
  cho('CHO', 'PAR', '丁'),
  han('HAN', 'IMPAR', '半');

  const ChohanSide(this.label, this.meaning, this.kanji);

  final String label;
  final String meaning;
  final String kanji;
}

/// Una tirada de dos dados.
class ChohanRoll {
  const ChohanRoll(this.a, this.b)
    : assert(a >= 1 && a <= 6),
      assert(b >= 1 && b <= 6);

  final int a;
  final int b;

  int get sum => a + b;
  ChohanSide get side => sum.isEven ? ChohanSide.cho : ChohanSide.han;

  /// Dobles ("zorome"): solo es un nombre, no cambia el pago.
  bool get doubles => a == b;
}

/// Una ronda jugada: lo apostado, la tirada y lo que se cobra.
class ChohanRound {
  const ChohanRound(this.side, this.bet, this.roll);

  final ChohanSide side;
  final int bet;
  final ChohanRoll roll;

  bool get won => roll.side == side;

  /// Comisión de la casa: el 5 % de la ganancia.
  int get commission => won ? bet * ChohanGame.commissionPercent ~/ 100 : 0;

  /// Lo que vuelve al monedero: la apuesta y la ganancia sin la comisión.
  int get payout => won ? 2 * bet - commission : 0;

  /// Ganancia neta (negativa si se pierde).
  int get net => payout - bet;
}

/// Chō-han (丁半): el juego de dados de los bakuto. El tsubofuri agita dos
/// dados en el cubilete, lo deja boca abajo y se apuesta a par o impar.
///
/// Par e impar salen 18 de 36 veces cada uno. Al ganar se cobra 1 a 1 menos
/// una comisión del 5 % sobre lo ganado (la parte de la casa), así que el
/// RTP es exactamente 1/2 × 1,95 = 97,5 %.
class ChohanGame {
  ChohanGame(this.wallet, {Random? random})
    : _random = random ?? Random.secure();

  /// Múltiplos de 20 para que la comisión del 5 % sea siempre entera.
  static const bets = [20, 40, 100, 200, 400, 1000];
  static const commissionPercent = 5;

  /// RTP exacto: 97,5 %.
  static const double theoreticalRtp = 0.5 * (200 - commissionPercent) / 100;

  final Wallet wallet;
  final Random _random;

  /// Tirada bajo el cubilete, todavía sin destapar.
  ChohanRoll? _pending;
  bool get shaken => _pending != null;

  /// Últimas tiradas destapadas, la más nueva al final.
  final List<ChohanRoll> history = [];
  static const historyLength = 12;

  int rounds = 0;
  int cho = 0;
  int han = 0;

  /// Agita el cubilete: los dados quedan decididos, tapados. Si ya estaban
  /// agitados no cambia nada.
  void shake() {
    _pending ??= ChohanRoll(_random.nextInt(6) + 1, _random.nextInt(6) + 1);
  }

  /// Apuesta a [side] y destapa. Cobra la apuesta y paga en el acto.
  /// `null` si el cubilete no está agitado, la apuesta no vale o no alcanza.
  ChohanRound? bet(ChohanSide side, int amount) {
    final roll = _pending;
    if (roll == null || !bets.contains(amount) || !wallet.tryBet(amount)) {
      return null;
    }
    _pending = null;
    final round = ChohanRound(side, amount, roll);
    wallet.credit(round.payout);
    history.add(roll);
    if (history.length > historyLength) history.removeAt(0);
    rounds++;
    if (roll.side == ChohanSide.cho) {
      cho++;
    } else {
      han++;
    }
    return round;
  }
}
