import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui';

import 'package:card_table_engine/card_table_engine.dart';
import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/holdem/holdem_session.dart';
import '../bakuto_game.dart';
import '../ui/card_art.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

/// Piensa la jugada de un bot. En la app va en otro isolate (Monte Carlo);
/// los tests pueden pasar uno directo.
typedef BotThinker = Future<BotDecision> Function(
  BotSituation situation,
  BotPersonality personality,
  int seed,
);

/// Calcula la probabilidad de ganar contra manos al azar.
typedef EquityCalculator = Future<double> Function(
  List<PlayingCard> hole,
  List<PlayingCard> board,
  int opponents,
);

Future<BotDecision> _isolateThinker(
  BotSituation situation,
  BotPersonality personality,
  int seed,
) => Isolate.run(
  () => PokerBotBrain(random: math.Random(seed)).decide(situation, personality),
);

Future<double> _isolateEquity(
  List<PlayingCard> hole,
  List<PlayingCard> board,
  int opponents,
) => Isolate.run(
  () =>
      PokerBotBrain().estimateEquity(hole, board, opponents, iterations: 1500),
);

/// Dónde se sienta cada uno (esquina superior izquierda de su recuadro,
/// relativa a x0 y top). Índice = asiento de la mesa (0 = tú, abajo).
const _seatPos = <(double, double)>[
  (0, 0), // tú: zona propia abajo
  (2, 148), // KENJI, izquierda
  (2, 32), // IWAO, arriba a la izquierda
  (94, 32), // HANA, arriba
  (186, 32), // RAIDEN, arriba a la derecha
  (186, 148), // SORA, derecha
];

enum _Phase { eligiendo, jugando, mostrando, fin }

/// Texas Hold'em no-limit contra cinco bots.
class HoldemScene extends Component with HasGameReference<BakutoGame> {
  HoldemScene({this.random, BotThinker? thinker, EquityCalculator? equity})
    : thinker = thinker ?? _isolateThinker,
      equity = equity ?? _isolateEquity;

  final math.Random? random;
  final BotThinker thinker;
  final EquityCalculator equity;

  HoldemSession? session;
  late final math.Random _rng = random ?? math.Random();

  late double top;
  late double x0;
  late final ChipCounter counter;

  // Selección de mesa.
  final List<PixelButton> _tableButtons = [];

  // Controles de tu turno.
  late final PixelButton _fold;
  late final PixelButton _call;
  late final PixelButton _raise;
  late final PixelButton _minus;
  late final PixelButton _plus;
  late final List<PixelButton> _presets;
  late final PixelButton _next;
  late final PixelButton _calcButton;

  _Phase _phase = _Phase.eligiendo;
  double _t = 0;

  /// El bot de turno está pensando (o esperando su pausa).
  bool _thinking = false;
  double _actAt = 0;

  /// Cartas comunes que ya se ven (se destapan con pausa).
  int shownBoard = 0;
  double _boardAt = 0;

  /// Rivales cuyas cartas ya se enseñaron en el showdown.
  final Set<String> shownHands = {};
  double _showAt = 0;

  /// Mensaje central (quién gana, recompras...).
  String message = '';
  String message2 = '';

  /// Cuánto quieres subir (apuesta total de la calle).
  int raiseTarget = 0;

  /// Probabilidad de ganar (calculadora), por calle.
  double? winChance;
  String _equityKey = '';

  bool get calc => game.settings.holdemCalc;
  bool get revealing => _phase == _Phase.mostrando;

  @override
  Future<void> onLoad() async {
    top = game.safeTop;
    x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();
    add(_Felt(this));
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(52, 16),
        position: Vector2(x0 + 4, top + 6),
        color: Palette.wood,
        onPressed: leave,
      ),
    );
    counter = ChipCounter(position: Vector2(x0 + 60, top + 6));
    add(counter);
    _calcButton = PixelButton(
      label: '',
      size: Vector2(76, 16),
      position: Vector2(x0 + 160, top + 6),
      color: Palette.wood,
      onPressed: () => game.settings.holdemCalc = !calc,
    );
    add(_calcButton);

    for (final (k, st) in HoldemStakes.values.indexed) {
      final b = PixelButton(
        label: st.label,
        size: Vector2(200, 24),
        position: Vector2(x0 + 20, top + 150 + k * 50.0),
        color: k == 0 ? Palette.lantern : Palette.wood,
        sound: Sfx.chipsStack,
        onPressed: () => sit(st),
      );
      _tableButtons.add(b);
    }
    addAll(_tableButtons);

    Vector2 off() => Vector2(x0, -300);
    _minus = PixelButton(
      label: '-',
      size: Vector2(36, 20),
      position: off(),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: () => _nudge(-1),
    );
    _plus = PixelButton(
      label: '+',
      size: Vector2(36, 20),
      position: off(),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: () => _nudge(1),
    );
    _presets = [
      for (final (label, f) in const [
        ('MÍN', 0.0),
        ('1/2 BOTE', 0.5),
        ('BOTE', 1.0),
        ('TODO', -1.0),
      ])
        PixelButton(
          label: label,
          size: Vector2(56, 18),
          position: off(),
          color: Palette.wood,
          sound: Sfx.chipsHandle,
          onPressed: () => _preset(f),
        ),
    ];
    _fold = PixelButton(
      label: 'NO VA',
      size: Vector2(64, 24),
      position: off(),
      color: Palette.wood,
      sound: Sfx.cardSlide,
      onPressed: () => _mine(() => session!.fold()),
    );
    _call = PixelButton(
      label: '',
      size: Vector2(96, 24),
      position: off(),
      color: Palette.feltDark,
      sound: Sfx.chipsHandle,
      onPressed: () => _mine(() => session!.call()),
    );
    _raise = PixelButton(
      label: 'SUBIR',
      size: Vector2(64, 24),
      position: off(),
      sound: Sfx.chipsStack,
      onPressed: () => _mine(() => session!.raiseTo(raiseTarget)),
    );
    _next = PixelButton(
      label: 'SIGUIENTE MANO',
      size: Vector2(232, 24),
      position: off(),
      sound: Sfx.cardShuffle,
      onPressed: nextHand,
    );
    addAll([_minus, _plus, ..._presets, _fold, _call, _raise, _next]);
  }

  @override
  void onRemove() {
    session?.leave(); // por si se sale sin VOLVER
    super.onRemove();
  }

  void leave() {
    session?.leave();
    game.goBack();
  }

  /// Te sientas en una mesa.
  void sit(HoldemStakes stakes) {
    final s = HoldemSession(game.wallet, stakes: stakes, random: random);
    if (!s.sit()) {
      message = 'NO TE LLEGA';
      message2 = 'NECESITAS ${formatChips(stakes.buyIn)} FICHAS';
      return;
    }
    session = s;
    message = '';
    message2 = '';
    nextHand();
  }

  void nextHand() {
    final s = session;
    if (s == null || s.table.handInProgress) return;
    if (s.myStack == 0) {
      // Recompra.
      if (!s.sit()) {
        message = 'NO TE LLEGA PARA RECOMPRAR';
        return;
      }
    }
    _handStart = s.myStack;
    s.startHand();
    _phase = _Phase.jugando;
    shownBoard = 0;
    shownHands.clear();
    winChance = null;
    _equityKey = '';
    message = s.rebought.isEmpty ? '' : '${s.rebought.join(', ')} RECOMPRA';
    message2 = '';
    _thinking = false;
    _actAt = _t + 0.6;
    game.sounds.play(Sfx.cardShuffle, volume: 0.6);
    _resetRaise();
  }

  void _resetRaise() {
    final s = session;
    if (s == null) return;
    raiseTarget = math.min(s.minRaiseTo, s.maxRaiseTo(HoldemSession.you));
  }

  void _nudge(int d) {
    final s = session!;
    final step = s.stakes.bigBlind;
    raiseTarget = (raiseTarget + d * step).clamp(
      math.min(s.minRaiseTo, s.maxRaiseTo(HoldemSession.you)),
      s.maxRaiseTo(HoldemSession.you),
    );
  }

  void _preset(double f) {
    final s = session!;
    final top = s.maxRaiseTo(HoldemSession.you);
    if (f < 0) {
      raiseTarget = top;
      return;
    }
    final owe = s.table.toCall(HoldemSession.you);
    final want = s.table.currentBet + ((s.table.pot + owe) * f).round();
    final unit = math.max(1, s.stakes.smallBlind);
    raiseTarget = ((want / unit).round() * unit).clamp(
      math.min(s.minRaiseTo, top),
      top,
    );
  }

  void _mine(void Function() move) {
    final s = session;
    if (s == null || !s.myTurn || _boardPending) return;
    move();
    _afterAction();
  }

  bool get _boardPending => shownBoard < _boardTarget;

  int get _boardTarget {
    final s = session;
    if (s == null) return 0;
    final out = s.table.outcome;
    if (out != null && !out.byFold) return 5;
    return s.table.board.length;
  }

  void _afterAction() {
    final s = session!;
    _actAt = _t + 0.55 + _rng.nextDouble() * 0.4;
    if (s.handOver) {
      _phase = _Phase.mostrando;
      _showAt = _t + 0.5;
    }
    _resetRaise();
  }

  /// Juega el turno de un bot (pensando en otro isolate).
  Future<void> _botTurn() async {
    final s = session!;
    final situation = s.botSituation();
    if (situation == null) return;
    _thinking = true;
    final id = s.turn!.id;
    final hand = s.handsPlayed;
    final d = await thinker(
      situation,
      s.turnPersonality,
      _rng.nextInt(1 << 30),
    );
    // La mesa pudo cambiar (has salido...): solo si sigue siendo su turno.
    if (session != s || s.handsPlayed != hand || s.turn?.id != id) {
      _thinking = false;
      return;
    }
    final a = s.applyBotDecision(d);
    _thinking = false;
    if (a != null) {
      game.sounds.play(switch (a.act) {
        HoldemAct.noVa => Sfx.cardSlide,
        HoldemAct.pasa => Sfx.click,
        _ => Sfx.chipsHandle,
      }, volume: 0.6);
    }
    _afterAction();
  }

  void _updateEquity() {
    final s = session;
    if (s == null || !calc || !s.me.inHand) return;
    final opp = s.table.seats
        .where((o) => o.inHand && o.id != HoldemSession.you)
        .length;
    final board = s.table.board.take(shownBoard).toList();
    final key = '${s.handsPlayed}:${board.length}:$opp';
    if (key == _equityKey) return;
    _equityKey = key;
    winChance = null;
    equity(s.me.hole, board, opp).then((v) {
      if (_equityKey == key) winChance = v;
    }).ignore();
  }

  @override
  void update(double dt) {
    _t += dt;
    final s = session;
    _calcButton.label = calc ? 'CALC SÍ' : 'CALC NO';
    for (final b in _tableButtons) {
      b.position.y = s == null
          ? top + 150 + _tableButtons.indexOf(b) * 50.0
          : -300;
      b.enabled = s == null;
    }
    if (s == null) {
      _layoutControls(myTurn: false, over: false);
      return;
    }

    // Destapa las cartas comunes de una en una calle.
    if (_boardPending && _t >= _boardAt) {
      final target = _boardTarget;
      shownBoard = shownBoard == 0 ? math.min(3, target) : shownBoard + 1;
      _boardAt = _t + 0.7;
      _actAt = math.max(_actAt, _t + 0.5);
      game.sounds.play(Sfx.cardPlace, volume: 0.6);
    }

    if (_phase == _Phase.jugando &&
        !s.handOver &&
        !s.myTurn &&
        !_thinking &&
        !_boardPending &&
        _t >= _actAt) {
      unawaited(_botTurn());
    }

    if (_phase == _Phase.mostrando && !_boardPending && _t >= _showAt) {
      final out = s.table.outcome!;
      final pending = out.hands.keys
          .where((id) => id != HoldemSession.you && !shownHands.contains(id))
          .toList();
      if (!out.byFold && pending.isNotEmpty) {
        shownHands.add(pending.first);
        _showAt = _t + 0.6;
        game.sounds.play(Sfx.cardFan, volume: 0.6);
      } else {
        _finishHand(out);
      }
    }

    _updateEquity();
    final myTurn =
        _phase == _Phase.jugando && s.myTurn && !_boardPending && !s.handOver;
    if (myTurn && !_wasMyTurn) game.sounds.play(Sfx.turno, volume: 0.6);
    _wasMyTurn = myTurn;
    _layoutControls(myTurn: myTurn, over: _phase == _Phase.fin);
  }

  /// Fichas delante al empezar la mano: lo que falte al final (sin contar
  /// el bote ganado) es lo que se apostó.
  int _handStart = 0;

  void _finishHand(HandOutcome out) {
    final s = session!;
    final won = out.payouts[HoldemSession.you] ?? 0;
    game.recordRound(
      RoundEvent(
        GameId.holdem,
        wagered: math.max(0, _handStart - (s.myStack - won)),
        payout: won,
      ),
    );
    _phase = _Phase.fin;
    final mine = out.payouts[HoldemSession.you] ?? 0;
    final names = out.winners.join(' Y ');
    if (out.byFold) {
      message =
          '${out.winners.single == HoldemSession.you ? 'GANAS' : 'GANA $names'}'
          ' ${formatChips(out.payouts.values.first)}';
      message2 = 'LOS DEMÁS NO VAN';
    } else {
      final rank = out.hands[out.winners.first]!.rank;
      message = out.winners.length > 1
          ? 'EMPATE: $names'
          : (out.winners.single == HoldemSession.you
                ? 'GANAS ${formatChips(mine)}'
                : 'GANA $names');
      message2 = 'CON ${kHandNames[rank]}';
    }
    if (mine > 0) {
      game.sounds.play(Sfx.chipsStack);
      game.fanfare();
    }
    if (s.myStack == 0) {
      message2 = 'TE HAS QUEDADO SIN FICHAS';
    }
  }

  /// Fichas que enseña cada asiento: mientras se destapa el showdown, aún
  /// sin lo que va a cobrar (para no adelantar el resultado).
  int shownStack(TexasSeat seat) {
    final out = session?.table.outcome;
    if (out == null || _phase == _Phase.fin) return seat.chips;
    return seat.chips - (out.payouts[seat.id] ?? 0);
  }

  bool winner(String id) =>
      _phase == _Phase.fin && (session?.table.outcome?.payouts[id] ?? 0) > 0;

  /// Para avisar una sola vez cuando pasa a ser tu turno.
  bool _wasMyTurn = false;

  void _layoutControls({required bool myTurn, required bool over}) {
    final s = session;
    void place(PixelButton b, double x, double y, bool show) {
      b.position
        ..x = x0 + x
        ..y = show ? top + y : -300;
    }

    final canRaise = myTurn && s!.canRaise(HoldemSession.you);
    place(_minus, 4, 370, canRaise);
    place(_plus, 200, 370, canRaise);
    for (final (k, b) in _presets.indexed) {
      place(b, 4 + k * 58.0, 394, canRaise);
    }
    place(_fold, 4, 420, myTurn);
    place(_call, 72, 420, myTurn);
    place(_raise, 172, 420, myTurn);
    place(_next, 4, 420, over);
    if (myTurn) {
      final owe = s!.table.toCall(HoldemSession.you);
      final mine = s.myStack;
      _call.label = owe == 0
          ? 'PASAR'
          : (owe >= mine
                ? 'ALL-IN ${formatChips(mine)}'
                : 'IGUALAR ${formatChips(owe)}');
      _raise.enabled = canRaise;
      _raise.label = raiseTarget >= s.maxRaiseTo(HoldemSession.you)
          ? 'ALL-IN'
          : 'SUBIR';
    }
    if (over && s != null) {
      _next.label = s.myStack == 0
          ? 'RECOMPRAR (${formatChips(s.stakes.buyIn)})'
          : 'SIGUIENTE MANO';
    }
  }

  bool get thinking => _thinking;

  /// La mano terminó y se ve el resultado (botón SIGUIENTE MANO).
  bool get handFinished => _phase == _Phase.fin;

  /// Te toca y ya se ven las cartas: los botones están activos.
  bool get canAct =>
      _phase == _Phase.jugando &&
      (session?.myTurn ?? false) &&
      !_boardPending &&
      !(session?.handOver ?? true);

  /// Botones de tu turno (para los tests): NO VA, PASAR/IGUALAR y SUBIR.
  void pressFold() => _mine(() => session!.fold());
  void pressCall() => _mine(() => session!.call());
  void pressRaise() => _mine(() => session!.raiseTo(raiseTarget));
  void preset(double potFraction) => _preset(potFraction);
}

/// Mesa, asientos, cartas y textos.
class _Felt extends Component with HasGameReference<BakutoGame> {
  _Felt(this.s) : super(priority: -10);

  final HoldemScene s;
  final _text = PixelFont.body(color: Palette.paper);
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _dim = PixelFont.body(color: Palette.grey);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _ink = PixelFont.body(color: Palette.ink);
  final _cyan = PixelFont.body(color: Palette.neonCyan);
  final _title = PixelFont.title(color: Palette.goldLight);

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final w = game.size.x;
    final top = s.top;
    final x0 = s.x0;
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);

    final session = s.session;
    if (session == null) {
      _chooser(c, w, top, x0);
      return;
    }

    // Mesa: tapete con esquinas escalonadas y barandilla de madera.
    final fy = top + 26;
    const fh = 334.0;
    for (final (inset, color) in [
      (0.0, Palette.wood),
      (3.0, Palette.feltDark),
      (5.0, Palette.felt),
    ]) {
      for (var k = 0; k < 4; k++) {
        final cut = (4 - k) * 3.0;
        Px.rect(
          c,
          inset + cut,
          fy + inset + k,
          w - 2 * (inset + cut),
          1,
          color,
        );
        Px.rect(
          c,
          inset + cut,
          fy + fh - inset - k - 1,
          w - 2 * (inset + cut),
          1,
          color,
        );
      }
      Px.rect(
        c,
        inset,
        fy + inset + 4,
        w - 2 * inset,
        fh - 2 * inset - 8,
        color,
      );
    }

    final table = session.table;
    // Bote y cartas comunes.
    // El bote se ve hasta que se reparte.
    final pot = table.outcome == null || s.revealing ? table.pot : 0;
    if (pot > 0) {
      Px.coin(c, w / 2 - 34, top + 106);
      _gold.render(
        c,
        'BOTE ${formatChips(pot)}',
        Vector2(w / 2 + 4, top + 109),
        anchor: Anchor.center,
      );
    }
    final board = table.fullBoard;
    for (var k = 0; k < 5; k++) {
      final bx = x0 + 58 + k * 25.0;
      final by = top + 118;
      if (k < s.shownBoard) {
        CardArt.draw(c, board[k], bx, by, faceUp: true);
      } else {
        Px.rect(c, bx, by, CardArt.w, CardArt.h, Palette.feltDark);
      }
    }

    // Mensaje central.
    if (s.message.isNotEmpty) {
      _gold.render(
        c,
        s.message,
        Vector2(w / 2, top + 166),
        anchor: Anchor.center,
      );
    }
    if (s.message2.isNotEmpty) {
      _text.render(
        c,
        s.message2,
        Vector2(w / 2, top + 178),
        anchor: Anchor.center,
      );
    }

    // Rivales.
    for (var i = 1; i < 6; i++) {
      _seat(c, session, i, x0 + _seatPos[i].$1, top + _seatPos[i].$2);
    }
    _me(c, session, w, top, x0);

    // Pie.
    _dim.render(
      c,
      "HOLD'EM NO LIMIT · ${session.stakes.label}",
      Vector2(w / 2, top + 456),
      anchor: Anchor.center,
    );
    _dim.render(
      c,
      'SIN DINERO REAL',
      Vector2(w / 2, top + 468),
      anchor: Anchor.center,
    );
  }

  void _chooser(Canvas c, double w, double top, double x0) {
    _title.render(
      c,
      "TEXAS HOLD'EM",
      Vector2(w / 2, top + 44),
      anchor: Anchor.center,
    );
    _grey.render(
      c,
      'NO LIMIT CONTRA CINCO RIVALES',
      Vector2(w / 2, top + 64),
      anchor: Anchor.center,
    );
    _grey.render(
      c,
      'ELIGE MESA: TE SIENTAS CON 100 CIEGAS',
      Vector2(w / 2, top + 76),
      anchor: Anchor.center,
    );
    _grey.render(
      c,
      'Y VUELVEN AL MONEDERO AL LEVANTARTE',
      Vector2(w / 2, top + 88),
      anchor: Anchor.center,
    );
    for (final (k, st) in HoldemStakes.values.indexed) {
      _dim.render(
        c,
        'ENTRAS CON ${formatChips(st.buyIn)}',
        Vector2(w / 2, top + 182 + k * 50.0),
        anchor: Anchor.center,
      );
    }
    final ry = top + 310;
    _gold.render(c, 'RIVALES', Vector2(x0 + 20, ry));
    for (final (k, b) in HoldemBot.all.indexed) {
      _text.render(c, b.name, Vector2(x0 + 20, ry + 14 + k * 12.0));
      _grey.render(
        c,
        b.style,
        Vector2(x0 + 220, ry + 14 + k * 12.0),
        anchor: Anchor.topRight,
      );
    }
    if (s.message.isNotEmpty) {
      _gold.render(
        c,
        s.message,
        Vector2(w / 2, top + 112),
        anchor: Anchor.center,
      );
      _text.render(
        c,
        s.message2,
        Vector2(w / 2, top + 124),
        anchor: Anchor.center,
      );
    }
  }

  void _seat(Canvas c, HoldemSession session, int i, double x, double y) {
    final table = session.table;
    final seat = table.seats[i];
    final turn = table.currentSeat == seat && !session.handOver;
    final dealt = seat.hole.isNotEmpty;
    final out = !dealt || seat.folded;
    final won = s.winner(seat.id);
    Px.box(
      c,
      x,
      y,
      52,
      70,
      fill: Palette.night,
      border: won ? Palette.gold : (turn ? Palette.goldLight : Palette.ink),
    );
    (out ? _dim : _text).render(c, seat.id, Vector2(x + 4, y + 3));
    (out ? _dim : _gold).render(
      c,
      formatChips(s.shownStack(seat)),
      Vector2(x + 4, y + 13),
    );
    if (i == table.dealerIndex) _dealer(c, x + 44, y + 4);

    final show = s.shownHands.contains(seat.id);
    if (dealt && !seat.folded) {
      for (var k = 0; k < 2; k++) {
        CardArt.draw(c, seat.hole[k], x + 2 + k * 24.0, y + 23, faceUp: show);
      }
    }

    // Bocadillo: lo que hizo, o pensando.
    String? bubble;
    if (turn && s.thinking) {
      bubble = '...';
    } else if (won) {
      bubble = '+${shortChips(table.outcome!.payouts[seat.id]!)}';
    } else if (show) {
      bubble = kShortHandNames[table.outcome!.hands[seat.id]!.rank];
    } else {
      bubble = session.lastAction[seat.id]?.short;
    }
    if (bubble != null) {
      final paint = won ? _ink : _text;
      if (won) Px.rect(c, x + 1, y + 59, 50, 10, Palette.gold);
      paint.render(c, bubble, Vector2(x + 26, y + 64), anchor: Anchor.center);
    }
  }

  void _me(Canvas c, HoldemSession session, double w, double top, double x0) {
    final table = session.table;
    final me = session.me;
    final y = top + 222;
    final turn = session.myTurn && !session.handOver;
    final won = s.winner(me.id);
    // Cartas grandes.
    if (me.hole.isNotEmpty) {
      for (var k = 0; k < 2; k++) {
        final cx = w / 2 - 47 + k * 50.0;
        if (me.folded) {
          Px.rect(c, cx, y, CardArt.bigW, CardArt.bigH, Palette.feltDark);
        } else {
          CardArt.drawBig(c, me.hole[k], cx, y, faceUp: true);
        }
      }
    }
    if (turn) Px.rect(c, w / 2 - 50, y + 63, 100, 2, Palette.goldLight);
    // Tus fichas y lo que hiciste.
    _text.render(c, 'TÚ', Vector2(x0 + 8, y + 4));
    _gold.render(c, formatChips(s.shownStack(me)), Vector2(x0 + 8, y + 16));
    if (table.dealerIndex == 0) _dealer(c, x0 + 52, y + 2);
    final a = session.lastAction[me.id];
    final mine = won
        ? '+${formatChips(table.outcome!.payouts[me.id]!)}'
        : a?.label;
    if (mine != null) {
      (won ? _gold : _text).render(
        c,
        mine,
        Vector2(x0 + 232, y + 4),
        anchor: Anchor.topRight,
      );
    }
    if (turn) {
      _cyan.render(
        c,
        'TE TOCA',
        Vector2(x0 + 232, y + 16),
        anchor: Anchor.topRight,
      );
    }

    // Tu jugada y la calculadora.
    final iy = y + 72;
    if (me.hole.isNotEmpty && !me.folded) {
      final board = table.fullBoard.take(s.shownBoard).toList();
      final r = currentRank(me.hole, board);
      _grey.render(
        c,
        'TIENES ${kHandNames[r]}',
        Vector2(w / 2, iy),
        anchor: Anchor.center,
      );
      if (s.calc && !session.handOver) {
        final p = s.winChance;
        final owe = table.toCall(me.id);
        final odds = owe > 0
            ? ' · TE BASTA ${(100 * owe / (table.pot + owe)).round()} %'
            : '';
        _cyan.render(
          c,
          p == null ? 'CALCULANDO...' : 'GANAS EL ${(p * 100).round()} %$odds',
          Vector2(w / 2, iy + 12),
          anchor: Anchor.center,
        );
      }
    }

    // Selector de subida.
    if (turn && session.canRaise(me.id)) {
      _gold.render(
        c,
        'SUBIR A ${formatChips(s.raiseTarget)}',
        Vector2(w / 2, top + 380),
        anchor: Anchor.center,
      );
    } else if (!session.handOver && !turn && me.inHand) {
      final who = table.currentSeat?.id;
      if (who != null) {
        _dim.render(
          c,
          'TURNO DE $who',
          Vector2(w / 2, top + 432),
          anchor: Anchor.center,
        );
      }
    }
  }

  void _dealer(Canvas c, double x, double y) {
    Px.disc(c, x, y + 1, 3, Palette.paper);
    Px.rect(c, x - 1, y, 2, 2, Palette.ink);
  }
}
