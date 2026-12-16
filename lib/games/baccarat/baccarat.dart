import 'dart:math';

import 'package:card_table_engine/card_table_engine.dart';

import '../../core/wallet.dart';

/// Dónde se puede apostar.
enum BaccaratSpot {
  jugador('JUGADOR', '1 A 1'),
  empate('EMPATE', '8 A 1'),
  banca('BANCA', '0,95 A 1');

  const BaccaratSpot(this.label, this.pays);

  final String label;
  final String pays;
}

/// Una mano repartida (punto banco), ya resuelta con la regla de la tercera
/// carta.
class BaccaratCoup {
  BaccaratCoup(this.player, this.banker);

  /// Cartas del jugador y de la banca, en el orden en que se reparten.
  final List<PlayingCard> player;
  final List<PlayingCard> banker;

  int get playerTotal => Baccarat.total(player);
  int get bankerTotal => Baccarat.total(banker);

  /// Algún 8 o 9 con las dos primeras cartas.
  bool get natural =>
      Baccarat.total(player.take(2)) >= 8 ||
      Baccarat.total(banker.take(2)) >= 8;

  BaccaratSpot get winner => playerTotal > bankerTotal
      ? BaccaratSpot.jugador
      : (bankerTotal > playerTotal ? BaccaratSpot.banca : BaccaratSpot.empate);

  /// Orden de reparto: J, B, J, B y luego las terceras cartas (J antes que B).
  List<(BaccaratSpot, PlayingCard)> get dealOrder => [
    (BaccaratSpot.jugador, player[0]),
    (BaccaratSpot.banca, banker[0]),
    (BaccaratSpot.jugador, player[1]),
    (BaccaratSpot.banca, banker[1]),
    if (player.length > 2) (BaccaratSpot.jugador, player[2]),
    if (banker.length > 2) (BaccaratSpot.banca, banker[2]),
  ];
}

/// Una ronda jugada: lo apostado en cada casilla, la mano y lo que se cobra.
class BaccaratRound {
  BaccaratRound(this.stakes, this.coup);

  final Map<BaccaratSpot, int> stakes;
  final BaccaratCoup coup;

  int get staked => stakes.values.fold(0, (a, b) => a + b);

  /// Lo que vuelve al monedero, contando las apuestas devueltas.
  int get payout => stakes.entries.fold(
    0,
    (a, e) => a + Baccarat.payout(e.key, e.value, coup.winner),
  );

  int get net => payout - staked;
}

/// Reglas de punto banco: las de siempre, sin decisiones del jugador.
abstract final class Baccarat {
  /// Puntos de una carta: el as vale 1, del 2 al 9 lo que marcan y las
  /// figuras y el 10, cero.
  static int point(PlayingCard c) => switch (c.value) {
    'A' => 1,
    '10' || 'J' || 'Q' || 'K' => 0,
    _ => int.parse(c.value),
  };

  /// Total de una mano: la cifra de las unidades de la suma.
  static int total(Iterable<PlayingCard> cards) =>
      cards.fold(0, (a, c) => a + point(c)) % 10;

  /// ¿Pide la banca tercera carta? [bank] es su total con dos cartas y
  /// [third] los puntos de la tercera carta del jugador (`null` si se plantó).
  static bool bankerDraws(int bank, int? third) {
    if (third == null) return bank <= 5;
    return switch (bank) {
      <= 2 => true,
      3 => third != 8,
      4 => third >= 2 && third <= 7,
      5 => third >= 4 && third <= 7,
      6 => third == 6 || third == 7,
      _ => false,
    };
  }

  /// Reparte una mano completa sacando cartas con [draw].
  static BaccaratCoup deal(PlayingCard Function() draw) {
    final p = [draw()];
    final b = [draw()];
    p.add(draw());
    b.add(draw());
    final coup = BaccaratCoup(p, b);
    if (coup.natural) return coup;
    int? third;
    if (total(p) <= 5) {
      p.add(draw());
      third = point(p[2]);
    }
    if (bankerDraws(total(b), third)) b.add(draw());
    return coup;
  }

  /// Lo que devuelve una apuesta de [stake] en [spot] si gana [winner]
  /// (apuesta incluida). Con empate, las apuestas a jugador y banca se
  /// devuelven.
  static int payout(BaccaratSpot spot, int stake, BaccaratSpot winner) {
    if (winner == BaccaratSpot.empate) {
      return spot == BaccaratSpot.empate ? 9 * stake : stake;
    }
    if (spot != winner) return 0;
    return spot == BaccaratSpot.banca
        ? stake + stake * (100 - commissionPercent) ~/ 100
        : 2 * stake;
  }

  /// Comisión de la casa sobre lo ganado a la banca.
  static const commissionPercent = 5;
}

/// Mesa de baccarat (punto banco) con un sabot de 8 barajas.
///
/// RTP (calculado de forma exacta en los tests): banca 98,94 %, jugador
/// 98,76 % y empate 85,64 %.
class BaccaratSession {
  BaccaratSession(this.wallet, {Random? random})
    : _random = random ?? Random.secure() {
    _shuffle();
  }

  static const decks = 8;

  /// Se baraja de nuevo cuando quedan menos cartas que esto (la carta de
  /// corte).
  static const reshuffleBelow = 52;

  /// Fichas: múltiplos de 20 para que la comisión del 5 % sea entera.
  static const chips = [20, 40, 100, 200, 400, 1000];

  final Wallet wallet;
  final Random _random;
  late Deck _shoe;

  /// Lo apostado ahora mismo en cada casilla (aún sin cobrar).
  final Map<BaccaratSpot, int> stakes = {
    for (final s in BaccaratSpot.values) s: 0,
  };

  int get staked => stakes.values.fold(0, (a, b) => a + b);

  /// Ganadores de las últimas manos, la más nueva al final.
  final List<BaccaratSpot> history = [];
  static const historyLength = 180; // 6 filas × 30 columnas

  int get cardsLeft => _shoe.length;

  /// `true` si la última mano empezó con un sabot recién barajado.
  bool shuffled = true;

  void _shuffle() {
    _shoe = Deck.shuffled(decks: decks, random: _random);
    shuffled = true;
  }

  /// Añade [amount] a [spot]. `false` si no alcanza el saldo.
  bool place(BaccaratSpot spot, int amount) {
    if (!chips.contains(amount) || staked + amount > wallet.balance) {
      return false;
    }
    stakes[spot] = stakes[spot]! + amount;
    return true;
  }

  void clear() {
    for (final s in BaccaratSpot.values) {
      stakes[s] = 0;
    }
  }

  /// Reparte una mano con las apuestas puestas (que se quedan en la mesa
  /// para la siguiente). Cobra y paga en el acto. `null` si no hay apuesta
  /// o no alcanza el saldo. [deck] fuerza las cartas (tests).
  BaccaratRound? deal({Deck? deck}) {
    final total = staked;
    if (total <= 0 || !wallet.tryBet(total)) return null;
    if (deck != null) {
      _shoe = deck;
      shuffled = false;
    } else if (_shoe.length < reshuffleBelow) {
      _shuffle();
    } else {
      shuffled = false;
    }
    final coup = Baccarat.deal(() => _shoe.draw());
    final round = BaccaratRound(Map.of(stakes), coup);
    wallet.credit(round.payout);
    history.add(coup.winner);
    if (history.length > historyLength) history.removeAt(0);
    return round;
  }
}
