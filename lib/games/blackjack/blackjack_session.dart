import 'dart:math';

import 'package:card_table_engine/card_table_engine.dart';

import '../../core/wallet.dart';

/// Reglas de la casa de Bakuto: 6 barajas, el crupier se planta en todos los
/// 17, el blackjack paga 3:2, seguro 2:1 y sin regla "Charlie".
const BlackjackRules kBakutoBlackjackRules = BlackjackRules(
  decks: 6,
  reshuffleBelow: 78, // se baraja de nuevo cuando queda 1/4 del sabot
  blackjackReturn: 2.5,
  charlieCards: 0,
  dealerHitsSoft17: false,
  offerInsurance: true,
);

/// Una partida de blackjack de un jugador contra el crupier, conectada al
/// [Wallet]. Envuelve la mesa de `card_table_engine` (paso a paso, para que la
/// interfaz pueda animar cada carta) y mantiene el monedero al día después de
/// cada acción: lo apostado sale del monedero y lo ganado vuelve a él.
class BlackjackSession {
  BlackjackSession(
    this.wallet, {
    BlackjackRules rules = kBakutoBlackjackRules,
    Random? random,
  }) : table = BlackjackTable(
         seats: [BlackjackSeat(kSeatId, 0)],
         rules: rules,
         stepByStep: true,
         random: random,
       );

  static const kSeatId = 'jugador';
  static const minBet = 10;

  final Wallet wallet;
  final BlackjackTable table;

  BlackjackSeat get seat => table.seats.first;
  BlackjackRoundPhase get phase => table.phase;
  BlackjackHand get dealer => table.dealer;
  List<BlackjackHand> get hands => seat.hands;
  int get handIndex => seat.handIndex;
  BlackjackHand? get currentHand =>
      phase == BlackjackRoundPhase.playerTurn ? seat.currentHand : null;
  SeatResult? get result => table.results[kSeatId];

  /// Se puede apostar: la ronda anterior terminó (o no empezó ninguna).
  bool get canBet =>
      phase == BlackjackRoundPhase.betting ||
      phase == BlackjackRoundPhase.settled;

  bool get isPlayerTurn => phase == BlackjackRoundPhase.playerTurn;
  bool get canDouble => isPlayerTurn && table.canDouble(kSeatId);
  bool get canSplit => isPlayerTurn && table.canSplit(kSeatId);
  bool get canInsure =>
      phase == BlackjackRoundPhase.insurance && table.canInsure(seat);
  int get insuranceCost => BlackjackTable.insuranceCost(seat);

  /// Apuesta [amount] fichas y abre la ronda. Devuelve `false` (sin cambiar
  /// nada) si no se puede apostar o no alcanza el saldo.
  bool placeBet(int amount) {
    if (!canBet || amount < minBet || !wallet.canAfford(amount)) return false;
    if (phase == BlackjackRoundPhase.settled) table.newRound();
    seat.chips = wallet.balance;
    table.placeBet(kSeatId, amount);
    _sync();
    return true;
  }

  /// Empieza el reparto; luego hay que llamar a [dealNextCard] hasta que
  /// devuelva `null`.
  void deal() => table.deal();

  /// Siguiente carta del reparto inicial, o `null` si el reparto terminó.
  PlayingCard? dealNextCard() => _synced(table.dealNextCard);

  void insure({required bool take}) =>
      _synced(() => table.insure(kSeatId, take: take));

  void hit() => _synced(() => table.hit(kSeatId));
  void stand() => _synced(() => table.stand(kSeatId));
  void doubleDown() => _synced(() => table.double(kSeatId));
  void split() => _synced(() => table.split(kSeatId));

  /// Turno del crupier: roba una carta o, al terminar, liquida la ronda y
  /// devuelve `null`.
  PlayingCard? dealerDraw() => _synced(table.dealerDraw);

  T _synced<T>(T Function() action) {
    final r = action();
    _sync();
    return r;
  }

  /// Lleva al monedero la diferencia entre las fichas del asiento y el saldo.
  void _sync() {
    final diff = seat.chips - wallet.balance;
    if (diff > 0) {
      wallet.credit(diff);
    } else if (diff < 0 && !wallet.tryBet(-diff)) {
      throw StateError('El monedero y la mesa no cuadran');
    }
  }
}
