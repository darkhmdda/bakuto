import 'dart:math';

import 'package:card_table_engine/card_table_engine.dart';

import '../../core/wallet.dart';

/// Niveles de mesa. Te sientas con 100 ciegas grandes.
enum HoldemStakes {
  baja(5, 10),
  media(25, 50),
  alta(100, 200);

  const HoldemStakes(this.smallBlind, this.bigBlind);

  final int smallBlind;
  final int bigBlind;
  int get buyIn => bigBlind * 100;
  String get label => 'CIEGAS $smallBlind/$bigBlind';
}

/// Un rival de la mesa: nombre, estilo y cómo lo describe el juego.
class HoldemBot {
  const HoldemBot(this.name, this.style, this.personality);

  final String name;
  final String style;
  final BotPersonality personality;

  static const all = [
    HoldemBot('KENJI', 'TIBURÓN', BotPersonality.shark),
    HoldemBot('IWAO', 'ROCA', BotPersonality.rock),
    HoldemBot('HANA', 'CALCULADORA', BotPersonality.calculator),
    HoldemBot('RAIDEN', 'LOCO', BotPersonality.maniac),
    HoldemBot('SORA', 'NOVATO', BotPersonality.fish),
  ];
}

/// Lo que hizo un jugador (para el bocadillo de su asiento).
enum HoldemAct { ciega, noVa, pasa, iguala, sube, allIn }

class HoldemAction {
  const HoldemAction(this.seat, this.act, this.amount);

  final String seat;
  final HoldemAct act;

  /// Fichas puestas en esta acción (o la apuesta total, al subir).
  final int amount;

  /// Versión corta para el bocadillo de un asiento (9 caracteres).
  String get short => switch (act) {
    HoldemAct.ciega => 'CIEGA ${shortChips(amount)}',
    HoldemAct.noVa => 'NO VA',
    HoldemAct.pasa => 'PASA',
    HoldemAct.iguala => 'VE ${shortChips(amount)}',
    HoldemAct.sube => 'SUBE ${shortChips(amount)}',
    HoldemAct.allIn => 'ALL-IN',
  };

  String get label => switch (act) {
    HoldemAct.ciega => 'CIEGA $amount',
    HoldemAct.noVa => 'NO VA',
    HoldemAct.pasa => 'PASA',
    HoldemAct.iguala => 'IGUALA $amount',
    HoldemAct.sube => 'SUBE A $amount',
    HoldemAct.allIn => 'ALL-IN $amount',
  };
}

/// 950 -> "950", 1234 -> "1,2K", 25000 -> "25K".
String shortChips(int n) {
  if (n < 1000) return '$n';
  if (n < 10000) {
    final d = (n / 100).round();
    return d % 10 == 0 ? '${d ~/ 10}K' : '${d ~/ 10},${d % 10}K';
  }
  return '${(n / 1000).round()}K';
}

/// Nombre de tu jugada con las cartas que se ven (también antes del flop,
/// donde el evaluador del paquete necesita cinco cartas).
HandRank currentRank(List<PlayingCard> hole, List<PlayingCard> board) {
  if (board.isEmpty) {
    return hole.length == 2 && hole[0].value == hole[1].value
        ? HandRank.onePair
        : HandRank.highCard;
  }
  return HandEvaluator.evaluate(hole, board).rank;
}

const kShortHandNames = {
  HandRank.highCard: 'CARTA',
  HandRank.onePair: 'PAREJA',
  HandRank.twoPair: 'D.PAREJA',
  HandRank.threeOfAKind: 'TRÍO',
  HandRank.straight: 'ESCALERA',
  HandRank.flush: 'COLOR',
  HandRank.fullHouse: 'FULL',
  HandRank.fourOfAKind: 'PÓKER',
  HandRank.straightFlush: 'E.COLOR',
  HandRank.royalFlush: 'E.REAL',
};

const kHandNames = {
  HandRank.highCard: 'CARTA ALTA',
  HandRank.onePair: 'PAREJA',
  HandRank.twoPair: 'DOBLE PAREJA',
  HandRank.threeOfAKind: 'TRÍO',
  HandRank.straight: 'ESCALERA',
  HandRank.flush: 'COLOR',
  HandRank.fullHouse: 'FULL',
  HandRank.fourOfAKind: 'PÓKER',
  HandRank.straightFlush: 'ESCALERA DE COLOR',
  HandRank.royalFlush: 'ESCALERA REAL',
};

/// Texas Hold'em no-limit de 6 contra 5 bots, sobre la mesa de
/// `card_table_engine`. Tus fichas de mesa salen del [Wallet] al sentarte y
/// vuelven al levantarte (y si la app se cierra, al abrirla).
///
/// Añade a la mesa del paquete la subida mínima de las reglas habituales:
/// subir al menos la ciega grande y al menos lo que se subió antes en la calle
/// (salvo all-in).
class HoldemSession {
  HoldemSession(
    this.wallet, {
    this.stakes = HoldemStakes.baja,
    Random? random,
    BotDifficulty difficulty = BotDifficulty.normal,
  }) : _random = random ?? Random.secure() {
    brain = PokerBotBrain(difficulty: difficulty, random: _random);
    table = TexasHoldemTable(
      seats: [
        TexasSeat(you, 0),
        for (final b in HoldemBot.all) TexasSeat(b.name, stakes.buyIn),
      ],
      smallBlind: stakes.smallBlind,
      bigBlind: stakes.bigBlind,
      random: _random,
    );
  }

  static const you = 'TÚ';

  final Wallet wallet;
  final HoldemStakes stakes;
  final Random _random;
  late final PokerBotBrain brain;
  late final TexasHoldemTable table;

  /// Última acción de cada asiento en la mano.
  final Map<String, HoldemAction> lastAction = {};

  /// Rivales que recompraron al quedarse sin fichas (para avisar).
  final List<String> rebought = [];

  bool seated = false;
  Street _street = Street.preFlop;
  int _lastRaise = 0;
  int handsPlayed = 0;

  /// Fichas con las que te sentaste (todas las compras) para el balance.
  int bought = 0;

  TexasSeat get me => table.seat(you);
  int get myStack => me.chips;
  HoldemBot bot(String id) => HoldemBot.all.firstWhere((b) => b.name == id);

  /// Te sientas con 100 ciegas grandes del monedero.
  bool sit() {
    if (!wallet.sitDown(stakes.buyIn)) return false;
    me.chips += stakes.buyIn;
    bought += stakes.buyIn;
    seated = true;
    _save();
    return true;
  }

  /// Te levantas: tus fichas (no las del bote) vuelven al monedero.
  void leave() {
    if (!seated) return;
    if (me.inHand && table.handInProgress) me.folded = true;
    wallet.standUp(me.chips);
    me.chips = 0;
    seated = false;
  }

  bool get canStart => seated && !table.handInProgress && me.chips > 0;

  void startHand({Deck? deck}) {
    rebought.clear();
    for (final s in table.seats) {
      if (s.id != you && s.chips == 0) {
        s.chips = stakes.buyIn; // el rival recompra
        rebought.add(s.id);
      }
    }
    lastAction.clear();
    table.startHand(deck: deck);
    handsPlayed++;
    _street = table.street;
    _lastRaise = stakes.bigBlind;
    lastAction[table.seats[table.smallBlindIndex].id] = HoldemAction(
      table.seats[table.smallBlindIndex].id,
      HoldemAct.ciega,
      table.seats[table.smallBlindIndex].committed,
    );
    lastAction[table.seats[table.bigBlindIndex].id] = HoldemAction(
      table.seats[table.bigBlindIndex].id,
      HoldemAct.ciega,
      table.seats[table.bigBlindIndex].committed,
    );
    _save();
  }

  bool get handOver => table.outcome != null;
  TexasSeat? get turn => table.currentSeat;
  bool get myTurn => turn?.id == you;

  /// A cuánto hay que subir como mínimo (apuesta total de la calle).
  int get minRaiseTo => table.currentBet + max(_lastRaise, stakes.bigBlind);

  /// Lo máximo: todo lo que tiene el que habla.
  int maxRaiseTo(String id) {
    final s = table.seat(id);
    return s.streetBet + s.chips;
  }

  bool canRaise(String id) => table.legalMoves(id).contains(PokerMove.raise);

  // --- Acciones ---------------------------------------------------------------

  void fold() => _act(you, () => table.fold(you), HoldemAct.noVa, 0);

  void call() {
    final owe = table.toCall(you);
    _act(
      you,
      () => table.call(you),
      owe == 0 ? HoldemAct.pasa : HoldemAct.iguala,
      min(owe, me.chips),
    );
  }

  /// Sube hasta [to] fichas en total en esta calle (se ajusta a la subida
  /// mínima; si no llega, es all-in).
  void raiseTo(int to) => _raise(you, to);

  void allIn() => _raise(you, maxRaiseTo(you));

  void _raise(String id, int to) {
    final s = table.seat(id);
    final top = maxRaiseTo(id);
    final target = min(top, max(to, minRaiseTo));
    final by = target - s.streetBet - table.toCall(id);
    if (by <= 0) {
      // No le llega para subir: iguala (all-in por menos si hace falta).
      final owe = table.toCall(id);
      _act(
        id,
        () => table.call(id),
        owe == 0 ? HoldemAct.pasa : HoldemAct.iguala,
        min(owe, s.chips),
      );
      return;
    }
    final before = table.currentBet;
    _act(
      id,
      () => table.raise(id, by),
      target == top ? HoldemAct.allIn : HoldemAct.sube,
      target,
    );
    final raised = table.currentBet - before;
    if (raised >= _lastRaise) _lastRaise = raised;
  }

  void _act(String id, void Function() move, HoldemAct act, int amount) {
    final street = table.street;
    move();
    final s = table.seat(id);
    // Igualar con todo lo que te queda también es all-in.
    lastAction[id] = act == HoldemAct.iguala && s.isAllIn
        ? HoldemAction(id, HoldemAct.allIn, s.streetBet)
        : HoldemAction(id, act, amount);
    if (table.street != street) _newStreet();
    _save();
  }

  void _newStreet() {
    _street = table.street;
    _lastRaise = stakes.bigBlind;
    // En cada calle nueva se borran los bocadillos de los que siguen.
    lastAction.removeWhere((id, a) => a.act != HoldemAct.noVa);
  }

  Street get street => _street;

  /// Lo que sabe el bot al que le toca (nunca las cartas de los demás), o
  /// `null` si no le toca a un bot.
  BotSituation? botSituation() {
    final s = turn;
    if (s == null || s.id == you) return null;
    return BotSituation(
      hole: s.hole,
      board: table.board,
      toCall: table.toCall(s.id),
      pot: table.pot,
      chips: s.chips,
      opponents: table.seats.where((o) => o.inHand && o.id != s.id).length,
      bigBlind: stakes.bigBlind,
    );
  }

  /// Estilo del bot al que le toca.
  BotPersonality get turnPersonality => bot(turn!.id).personality;

  /// Juega el turno del bot al que le toca, pensando aquí mismo (tests).
  HoldemAction? botStep() {
    final situation = botSituation();
    if (situation == null) return null;
    return applyBotDecision(brain.decide(situation, turnPersonality));
  }

  /// Aplica la decisión (pensada en otro isolate en la app) al bot de turno.
  HoldemAction? applyBotDecision(BotDecision d) {
    final s = turn;
    if (s == null || s.id == you) return null;
    switch (d.kind) {
      case BotActionKind.fold:
        if (table.toCall(s.id) == 0) {
          // Nunca se retira gratis: pasa.
          _act(s.id, () => table.call(s.id), HoldemAct.pasa, 0);
        } else {
          _act(s.id, () => table.fold(s.id), HoldemAct.noVa, 0);
        }
      case BotActionKind.call:
        final owe = table.toCall(s.id);
        _act(
          s.id,
          () => table.call(s.id),
          owe == 0 ? HoldemAct.pasa : HoldemAct.iguala,
          min(owe, s.chips),
        );
      case BotActionKind.raise:
        _raise(s.id, s.streetBet + table.toCall(s.id) + d.raiseBy);
    }
    return lastAction[s.id];
  }

  /// Guarda tus fichas de mesa (sin lo que está en el bote: si la app se
  /// cierra a media mano, cuenta como retirarte).
  void _save() {
    if (seated) wallet.updateTable(me.chips);
  }

  /// Fichas de todos los asientos más el bote (no cambia en una mano).
  int get chipsOnTable =>
      table.seats.fold(0, (a, s) => a + s.chips) + (handOver ? 0 : table.pot);
}
