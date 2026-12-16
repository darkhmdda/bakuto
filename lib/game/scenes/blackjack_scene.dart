import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:card_table_engine/card_table_engine.dart';
import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/blackjack/basic_strategy.dart';
import '../../games/blackjack/blackjack_session.dart';
import '../bakuto_game.dart';
import '../ui/card_art.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

enum _Stage { betting, dealing, insurance, player, dealer }

/// Estado visual de una carta: dónde está, a dónde va y hacia qué cara gira.
class _CardAnim {
  _CardAnim(this.x, this.y);

  double x;
  double y;
  double tx = 0;
  double ty = 0;

  /// Cara que debe mostrar y cara que muestra ahora (cambia a mitad de giro).
  bool faceUp = false;
  bool shownFace = false;

  /// Progreso del volteo (0..1) o `null` si no está girando.
  double? flip;

  bool get moving => x != tx || y != ty;
  bool get busy => moving || flip != null || faceUp != shownFace;
  bool get landed => !busy;
}

/// Mesa de blackjack: un jugador contra el crupier.
class BlackjackScene extends Component with HasGameReference<BakutoGame> {
  late final BlackjackSession session = BlackjackSession(game.wallet);

  /// Cartas en la mesa por identidad (en un sabot de 6 barajas se repiten).
  final _cards = LinkedHashMap<PlayingCard, _CardAnim>.identity();

  _Stage _stage = _Stage.betting;
  double _wait = 0;
  int _bet = 0;
  int _lastBet = BlackjackSession.minBet;
  int _shuffles = 0;

  /// Texto del resultado de la última ronda (se queda hasta la siguiente).
  String? _resultText;
  Color _resultColor = Palette.paper;

  late double _top;
  late double _cx;
  late double _x0;

  late final List<PixelButton> _betButtons;
  late final PixelButton _deal;
  late final List<PixelButton> _playButtons;
  late final PixelButton _hit, _stand, _double, _split;
  late final List<PixelButton> _insuranceButtons;
  late final PixelButton _advice;
  late final _AdviceFrame _frame;
  List<PixelButton> _shown = const [];

  @override
  Future<void> onLoad() async {
    _top = game.safeTop;
    _cx = (game.size.x / 2).floorToDouble();
    _x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();
    _bet = _clampBet(_lastBet);

    add(_TableView(this));
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(52, 16),
        position: Vector2(_x0 + 4, _top + 6),
        color: Palette.wood,
        onPressed: () => game.goBack(),
      ),
    );
    add(ChipCounter(position: Vector2(_x0 + 62, _top + 6)));
    _advice = PixelButton(
      label: '',
      size: Vector2(74, 16),
      position: Vector2(_x0 + 162, _top + 6),
      color: Palette.wood,
      onPressed: () =>
          game.settings.blackjackAdvice = !game.settings.blackjackAdvice,
    );
    add(_advice);
    _frame = _AdviceFrame();
    add(_frame);

    final row1 = _top + 386;
    final row2 = _top + 412;
    _betButtons = [
      for (final (i, v) in const [10, 50, 100, 500].indexed)
        PixelButton(
          label: '+$v',
          size: Vector2(54, 20),
          position: Vector2(_x0 + 4 + i * 59, row1),
          color: Palette.wood,
          sound: Sfx.chipsHandle,
          onPressed: () => _bet = _clampBet(_bet + v),
        ),
      PixelButton(
        label: 'BORRAR',
        size: Vector2(72, 22),
        position: Vector2(_x0 + 4, row2),
        color: Palette.wood,
        onPressed: () => _bet = 0,
      ),
      _deal = PixelButton(
        label: 'REPARTIR',
        size: Vector2(154, 22),
        position: Vector2(_x0 + 82, row2),
        sound: Sfx.chipsStack,
        onPressed: startRound,
      ),
    ];

    const half = 115.0;
    _playButtons = [
      _hit = _btn('PEDIR', _x0 + 4, row1, half, () => play(Jugada.pedir)),
      _stand = _btn(
        'PLANTARSE',
        _x0 + 121,
        row1,
        half,
        () => play(Jugada.plantarse),
      ),
      _double = _btn('DOBLAR', _x0 + 4, row2, half, () => play(Jugada.doblar)),
      _split = _btn(
        'DIVIDIR',
        _x0 + 121,
        row2,
        half,
        () => play(Jugada.dividir),
      ),
    ];
    _insuranceButtons = [
      _btn('SEGURO', _x0 + 4, row1, half, () => insure(take: true)),
      _btn('SIN SEGURO', _x0 + 121, row1, half, () => insure(take: false)),
    ];
    _show(_betButtons);
  }

  PixelButton _btn(
    String label,
    double x,
    double y,
    double w,
    void Function() a,
  ) => PixelButton(
    label: label,
    size: Vector2(w, 22),
    position: Vector2(x, y),
    onPressed: a,
  );

  /// Jugada del jugador en su turno (se ignora mientras algo se mueve).
  void play(Jugada j) {
    if (_busy || _stage != _Stage.player) return;
    switch (j) {
      case Jugada.pedir:
        session.hit();
      case Jugada.plantarse:
        session.stand();
      case Jugada.doblar:
        if (!session.canDouble) return;
        game.sounds.play(Sfx.chipsHandle);
        session.doubleDown();
      case Jugada.dividir:
        if (!session.canSplit) return;
        game.sounds.play(Sfx.chipsHandle);
        session.split();
    }
    _afterAction();
  }

  /// Respuesta a la oferta de seguro.
  void insure({required bool take}) {
    if (_busy || _stage != _Stage.insurance) return;
    if (take) game.sounds.play(Sfx.chipsHandle);
    session.insure(take: take);
    _afterAction();
  }

  void _show(List<PixelButton> buttons) {
    if (identical(buttons, _shown)) return;
    for (final b in _shown) {
      if (b.parent == this) remove(b);
    }
    addAll(buttons);
    _shown = buttons;
  }

  int _clampBet(int v) => math.min(v, game.wallet.balance);

  bool get _busy => _cards.values.any((c) => c.busy) || _wait > 0;

  // --- Flujo de la ronda ----------------------------------------------------

  void startRound() {
    if (_stage != _Stage.betting || !session.placeBet(_bet)) return;
    _lastBet = _bet;
    _cards.clear();
    _resultText = null;
    session.deal();
    _stage = _Stage.dealing;
    _wait = 0.2;
    _show(const []);
  }

  /// Tras cada paso de la lógica: decide la etapa y los botones.
  void _afterAction() {
    _layout();
    switch (session.phase) {
      case BlackjackRoundPhase.insurance:
        _stage = _Stage.insurance;
        _show(_insuranceButtons);
      case BlackjackRoundPhase.playerTurn:
        _stage = _Stage.player;
        _show(_playButtons);
      case BlackjackRoundPhase.dealerTurn:
        _stage = _Stage.dealer;
        _wait = 0.4;
        _show(const []);
      case BlackjackRoundPhase.settled:
        _settled();
      case BlackjackRoundPhase.betting || BlackjackRoundPhase.dealing:
        break;
    }
  }

  void _settled() {
    final r = session.result!;
    final n = formatChips(r.net.abs());
    final (text, color) = switch (r.outcome) {
      BlackjackOutcome.blackjack => ('¡BLACKJACK! +$n', Palette.goldLight),
      BlackjackOutcome.win ||
      BlackjackOutcome.charlie => ('GANAS +$n', Palette.goldLight),
      BlackjackOutcome.push => ('EMPATE', Palette.paper),
      BlackjackOutcome.bust => ('TE PASASTE -$n', Palette.greyLight),
      BlackjackOutcome.lose => ('PIERDES -$n', Palette.greyLight),
      BlackjackOutcome.insured =>
        r.net == 0
            ? ('EL SEGURO TE CUBRE', Palette.paper)
            : ('SEGURO COBRADO ${r.net > 0 ? '+' : '-'}$n', Palette.paper),
    };
    _resultText = text;
    _resultColor = color;
    if (r.net > 0) game.celebrate(r.net * 2, r.net);
    game.recordRound(
      RoundEvent(
        GameId.blackjack,
        wagered: r.returned - r.net,
        payout: r.returned,
        tags: {
          if (r.outcome == BlackjackOutcome.blackjack) 'blackjack',
          if (r.outcome == BlackjackOutcome.charlie) 'charlie',
        },
      ),
    );
    _stage = _Stage.betting;
    _bet = _clampBet(_lastBet);
    _show(_betButtons);
  }

  @override
  void update(double dt) {
    for (final c in _cards.values) {
      _animate(c, dt);
    }
    _wait = math.max(0, _wait - dt);

    if (session.table.shuffles != _shuffles) {
      _shuffles = session.table.shuffles;
      game.sounds.play(Sfx.cardShuffle);
    }

    final busy = _busy;
    if (!busy) {
      if (_stage == _Stage.dealing) {
        if (session.dealNextCard() != null) {
          _layout();
          _wait = 0.12;
        } else {
          _afterAction();
        }
      } else if (_stage == _Stage.dealer) {
        if (session.dealerDraw() != null) {
          _layout();
          _wait = 0.35;
        } else {
          _afterAction();
        }
      }
    }

    // Botones según lo que permite la mesa.
    final ready = !busy && _stage == _Stage.player;
    _hit.enabled = ready;
    _stand.enabled = ready;
    _double.enabled = ready && session.canDouble;
    _split.enabled = ready && session.canSplit;
    for (final b in _insuranceButtons) {
      b.enabled = !busy && _stage == _Stage.insurance;
    }
    _insuranceButtons.first.label =
        'SEGURO ${formatChips(session.insuranceCost)}';
    if (_stage == _Stage.betting) _bet = _clampBet(_bet);
    _deal.enabled = _stage == _Stage.betting && _bet >= BlackjackSession.minBet;
    _advice.label = game.settings.blackjackAdvice ? 'CONSEJO SÍ' : 'CONSEJO NO';

    final tip = !busy ? advice : null;
    _frame.target = switch (tip) {
      Jugada.pedir => _hit,
      Jugada.plantarse => _stand,
      Jugada.doblar => _double,
      Jugada.dividir => _split,
      null =>
        _stage == _Stage.insurance && !busy && game.settings.blackjackAdvice
            ? _insuranceButtons.last
            : null,
    };
  }

  /// Jugada recomendada si el modo consejo está activo y es tu turno.
  Jugada? get advice {
    final hand = session.currentHand;
    if (!game.settings.blackjackAdvice || hand == null) return null;
    return BasicStrategy.advise(
      hand,
      session.dealer.cards.first,
      canDouble: session.canDouble,
      canSplit: session.canSplit,
    );
  }

  void _animate(_CardAnim c, double dt) {
    if (c.moving) {
      const speed = 520.0;
      final dx = c.tx - c.x;
      final dy = c.ty - c.y;
      final d = math.sqrt(dx * dx + dy * dy);
      final step = speed * dt;
      if (d <= step) {
        c
          ..x = c.tx
          ..y = c.ty;
      } else {
        c
          ..x += dx / d * step
          ..y += dy / d * step;
      }
      return;
    }
    if (c.faceUp != c.shownFace || c.flip != null) {
      if (c.flip == null) game.sounds.play(Sfx.cardPlace, volume: 0.6);
      final f = (c.flip ?? 0) + dt / 0.22;
      if (f >= 0.5 && c.shownFace != c.faceUp) c.shownFace = c.faceUp;
      c.flip = f >= 1 ? null : f;
    }
  }

  // --- Posiciones -----------------------------------------------------------

  static const _dealerY = 54.0;
  static const _playerY = 200.0;

  double get shoeX => _x0 + 208;
  double get shoeY => _top + 34;

  /// Coloca cada carta de la lógica en su sitio de la mesa.
  void _layout() {
    final hideHole =
        session.phase == BlackjackRoundPhase.dealing ||
        session.phase == BlackjackRoundPhase.insurance ||
        session.phase == BlackjackRoundPhase.playerTurn;
    _place(session.dealer.cards, _cx, _top + _dealerY, 104, (i) {
      return !(i == 1 && hideHole);
    });
    final hands = session.hands;
    for (var h = 0; h < hands.length; h++) {
      final cx = hands.length == 1 ? _cx : _cx + (h == 0 ? -58 : 58);
      _place(hands[h].cards, cx, _top + _playerY, 108, (_) => true);
    }
  }

  void _place(
    List<PlayingCard> cards,
    double cx,
    double y,
    double maxW,
    bool Function(int) faceUp,
  ) {
    final n = cards.length;
    if (n == 0) return;
    final step = n == 1
        ? 0.0
        : math.min(14.0, ((maxW - CardArt.w) / (n - 1)).floorToDouble());
    final width = CardArt.w + step * (n - 1);
    final x0 = (cx - width / 2).floorToDouble();
    for (var i = 0; i < n; i++) {
      final a = _cards.putIfAbsent(cards[i], () {
        game.sounds.play(Sfx.cardSlide, volume: 0.7);
        return _CardAnim(shoeX, shoeY);
      });
      a
        ..tx = x0 + step * i
        ..ty = y
        ..faceUp = faceUp(i);
    }
  }

  /// Valor de las cartas ya colocadas y boca arriba de una mano.
  String? handLabel(List<PlayingCard> cards, {bool isSplit = false}) {
    final shown = [
      for (final c in cards)
        if (_cards[c] case final a? when a.landed && a.shownFace) c,
    ];
    if (shown.isEmpty) return null;
    final h = BlackjackHand(cards: shown, isSplit: isSplit);
    final v = h.handValue;
    if (h.isNatural && shown.length == cards.length) return 'BLACKJACK';
    if (v > 21) return '$v · SE PASA';
    if (h.isSoft && v < 21) return '${v - 10}/$v';
    return '$v';
  }
}

/// Recuadro dorado que parpadea alrededor de la jugada aconsejada.
class _AdviceFrame extends Component {
  _AdviceFrame() : super(priority: 10);

  PixelButton? target;
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final b = target;
    if (b == null || !b.isMounted || (_t * 3).floor().isOdd) return;
    final x = b.position.x - 2;
    final y = b.position.y - 2;
    final w = b.size.x + 4;
    final h = b.size.y + 4;
    Px.rect(canvas, x, y, w, 1, Palette.goldLight);
    Px.rect(canvas, x, y + h - 1, w, 1, Palette.goldLight);
    Px.rect(canvas, x, y, 1, h, Palette.goldLight);
    Px.rect(canvas, x + w - 1, y, 1, h, Palette.goldLight);
  }
}

/// Tapete, textos impresos, sabot, apuesta y cartas.
class _TableView extends Component with HasGameReference<BakutoGame> {
  _TableView(this.s) : super(priority: -10);

  final BlackjackScene s;

  final _rules = PixelFont.body(color: Palette.gold);
  final _label = PixelFont.body(color: Palette.goldDark);
  final _value = PixelFont.body(color: Palette.paper);
  final _paints = <Color, TextPaint>{};
  TextPaint _paint(Color color) =>
      _paints.putIfAbsent(color, () => PixelFont.body(color: color));
  final _grey = PixelFont.body(color: Palette.grey);
  final _kanji = PixelFont.title(color: Palette.feltDark);

  @override
  void render(Canvas c) {
    final w = game.size.x;
    final top = s._top;
    final cx = s._cx;
    final session = s.session;

    // Fondo de madera y tapete con barandillas.
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);
    final feltTop = top + 26;
    final feltBottom = top + 376;
    Px.rect(c, 0, feltTop - 4, w, 4, Palette.wood);
    Px.rect(c, 0, feltTop - 4, w, 1, Palette.woodLight);
    Px.rect(c, 0, feltTop, w, feltBottom - feltTop, Palette.felt);
    Px.rect(c, 0, feltBottom, w, 4, Palette.wood);
    Px.rect(c, 0, feltBottom, w, 1, Palette.woodLight);

    // Sabot.
    Px.box(
      c,
      s.shoeX - 3,
      s.shoeY - 3,
      CardArt.w + 6,
      CardArt.h + 6,
      fill: Palette.woodDark,
    );
    CardArt.back(c, s.shoeX, s.shoeY);

    // Textos impresos en el tapete.
    _label.render(c, 'CRUPIER', Vector2(cx, top + 44), anchor: Anchor.center);
    _kanji.render(c, '博徒', Vector2(cx, top + 300), anchor: Anchor.center);
    final ry = top + 116;
    Px.rect(c, cx - 100, ry, 200, 1, Palette.goldDark);
    _rules.render(
      c,
      'BLACKJACK PAGA 3 A 2',
      Vector2(cx, ry + 9),
      anchor: Anchor.center,
    );
    _rules.render(
      c,
      'EL CRUPIER SE PLANTA EN 17',
      Vector2(cx, ry + 20),
      anchor: Anchor.center,
    );
    _rules.render(
      c,
      'SEGURO PAGA 2 A 1',
      Vector2(cx, ry + 31),
      anchor: Anchor.center,
    );
    Px.rect(c, cx - 100, ry + 40, 200, 1, Palette.goldDark);

    // Valor de la mano del crupier.
    final dv = s.handLabel(session.dealer.cards);
    if (dv != null) _pill(c, dv, cx, top + 98);

    // Cartas.
    for (final MapEntry(key: card, value: a) in s._cards.entries) {
      final f = a.flip;
      final width = f == null
          ? CardArt.w
          : (CardArt.w * (1 - math.sin(f * math.pi))).clamp(2.0, CardArt.w);
      CardArt.draw(c, card, a.x, a.y, faceUp: a.shownFace, width: width);
    }

    // Valores de las manos del jugador y marca de la mano activa.
    final hands = session.hands;
    for (var i = 0; i < hands.length; i++) {
      final hx = hands.length == 1 ? cx : cx + (i == 0 ? -58 : 58);
      final v = s.handLabel(hands[i].cards, isSplit: hands[i].isSplit);
      if (v != null) _pill(c, v, hx, top + 244);
      if (hands.length > 1 &&
          s._stage == _Stage.player &&
          i == session.handIndex) {
        Px.rect(c, hx - 3, top + 192, 7, 1, Palette.goldLight);
        Px.rect(c, hx - 2, top + 193, 5, 1, Palette.goldLight);
        Px.rect(c, hx - 1, top + 194, 3, 1, Palette.goldLight);
      }
    }

    // Mensaje central: resultado, consejo o invitación a apostar.
    final (text, color) = _message();
    if (text != null) {
      _paint(color ?? Palette.paper)
          .render(c, text, Vector2(cx, top + 167), anchor: Anchor.center);
    }

    // Círculo de apuesta con fichas.
    final betY = top + 334;
    _ring(c, cx, betY, 24, Palette.goldDark);
    final bet = s._stage == _Stage.betting ? s._bet : session.seat.totalBet;
    final stack = bet == 0
        ? 0
        : math.min(8, 1 + (math.log(bet / 10) / math.ln2).floor());
    for (var i = 0; i < stack; i++) {
      Px.coin(c, cx - 3, betY - 6 - i * 2);
    }
    _value.render(
      c,
      bet == 0 ? 'APUESTA' : formatChips(bet),
      Vector2(cx, betY + 9),
      anchor: Anchor.center,
    );
    if (session.seat.insurance > 0 && s._stage != _Stage.betting) {
      _rules.render(
        c,
        'SEGURO ${formatChips(session.seat.insurance)}',
        Vector2(cx + 30, betY),
        anchor: Anchor.centerLeft,
      );
    }

    _grey.render(
      c,
      'APUESTA MÍNIMA 10 · SIN DINERO REAL',
      Vector2(cx, top + 452),
      anchor: Anchor.center,
    );
  }

  (String?, Color?) _message() {
    switch (s._stage) {
      case _Stage.betting:
        if (s._resultText != null) return (s._resultText, s._resultColor);
        if (game.wallet.balance < BlackjackSession.minBet) {
          return ('SIN FICHAS: RECARGA EN EL VESTÍBULO', Palette.greyLight);
        }
        return ('HAGAN SUS APUESTAS', null);
      case _Stage.insurance:
        return (
          game.settings.blackjackAdvice
              ? 'CONSEJO: SIN SEGURO'
              : 'EL CRUPIER MUESTRA UN AS',
          null,
        );
      case _Stage.player:
        final a = s.advice;
        if (a == null) return (null, null);
        return (
          'CONSEJO: ${switch (a) {
            Jugada.pedir => 'PEDIR',
            Jugada.plantarse => 'PLANTARSE',
            Jugada.doblar => 'DOBLAR',
            Jugada.dividir => 'DIVIDIR',
          }}',
          Palette.goldLight,
        );
      case _Stage.dealing || _Stage.dealer:
        return (null, null);
    }
  }

  /// Etiqueta oscura con el valor de una mano.
  void _pill(Canvas c, String text, double cx, double y) {
    final w = text.length * 6.0 + 8;
    Px.box(
      c,
      (cx - w / 2).floorToDouble(),
      y - 6,
      w,
      12,
      fill: Palette.feltDark,
    );
    _value.render(c, text, Vector2(cx, y), anchor: Anchor.center);
  }

  /// Anillo pixel de radio [r].
  void _ring(Canvas c, double cx, double cy, int r, Color color) {
    for (var dy = -r; dy <= r; dy++) {
      final outer = math.sqrt(r * r - dy * dy).round();
      final ri = r - 1;
      final inner = dy.abs() <= ri ? math.sqrt(ri * ri - dy * dy).round() : -1;
      if (inner < 0) {
        Px.rect(c, cx - outer, cy + dy, outer * 2 + 1, 1, color);
      } else {
        Px.rect(c, cx - outer, cy + dy, outer - inner, 1, color);
        Px.rect(c, cx + inner + 1, cy + dy, outer - inner, 1, color);
      }
    }
  }
}
