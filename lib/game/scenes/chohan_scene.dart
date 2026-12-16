import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/chohan/chohan.dart';
import '../bakuto_game.dart';
import '../ui/bet_selector.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

/// En qué punto de la ronda está la mesa.
enum ChohanPhase {
  /// Cubilete levantado: se puede agitar.
  libre,

  /// El cubilete se agita en el aire.
  agitando,

  /// Cubilete boca abajo sobre el tapete: se elige CHO o HAN.
  apostando,

  /// Se levanta el cubilete.
  destapando,
}

/// Chō-han: se agita el cubilete, se apuesta a par (丁) o impar (半) y se
/// destapa.
class ChohanScene extends Component with HasGameReference<BakutoGame> {
  ChohanScene({this.random});

  final math.Random? random;

  late final ChohanGame chohan = ChohanGame(game.wallet, random: random);

  static const double shakeTime = 0.9;
  static const double liftTime = 0.5;

  ChohanPhase phase = ChohanPhase.libre;
  ChohanSide? side;
  ChohanRound? lastRound;

  /// Mensaje bajo el tapete cuando no hay apuesta que enseñar.
  String message = 'AGITA EL CUBILETE';

  late double top;
  late double x0;
  late final ChipCounter counter;
  late final BetSelector bets;
  late final PixelButton _main;
  double _phaseTime = 0;
  double _t = 0;

  /// Altura del cubilete sobre el tapete (0 = apoyado).
  double get cupLift {
    switch (phase) {
      case ChohanPhase.libre:
      case ChohanPhase.agitando:
        return 50;
      case ChohanPhase.apostando:
        return 0;
      case ChohanPhase.destapando:
        return (50 * math.min(1, _phaseTime / liftTime)).roundToDouble();
    }
  }

  /// Bamboleo del cubilete mientras se agita.
  Vector2 get cupShake {
    if (phase != ChohanPhase.agitando) return Vector2.zero();
    final k = _phaseTime * 38;
    return Vector2(
      (math.sin(k) * 4).roundToDouble(),
      (math.cos(k * 1.3) * 3).roundToDouble(),
    );
  }

  /// Los dados se ven tras destapar (y hasta volver a agitar).
  bool get diceVisible =>
      lastRound != null &&
      (phase == ChohanPhase.libre ||
          (phase == ChohanPhase.destapando && _phaseTime > liftTime * 0.4));

  /// Se enseña el resultado de [lastRound].
  bool get revealed => phase == ChohanPhase.libre && lastRound != null;

  @override
  Future<void> onLoad() async {
    top = game.safeTop;
    x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();

    add(_Table(this));
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(52, 16),
        position: Vector2(x0 + 4, top + 6),
        color: Palette.wood,
        onPressed: () => game.goBack(),
      ),
    );
    counter = ChipCounter(position: Vector2(x0 + 140, top + 6));
    add(counter);
    for (final s in ChohanSide.values) {
      add(_SideArea(this, s));
    }
    bets = BetSelector(
      steps: ChohanGame.bets,
      position: Vector2(x0 + 4, top + 392),
    );
    add(bets);
    _main = PixelButton(
      label: 'AGITAR EL CUBILETE',
      size: Vector2(232, 24),
      position: Vector2(x0 + 4, top + 420),
      sound: null,
      onPressed: press,
    );
    add(_main);
  }

  /// AGITAR (con el cubilete levantado) o DESTAPAR (con apuesta elegida).
  void press() {
    switch (phase) {
      case ChohanPhase.libre:
        shake();
      case ChohanPhase.apostando:
        reveal();
      case ChohanPhase.agitando:
      case ChohanPhase.destapando:
        break;
    }
  }

  void shake() {
    if (phase != ChohanPhase.libre) return;
    chohan.shake();
    phase = ChohanPhase.agitando;
    _phaseTime = 0;
    lastRound = null;
    message = '';
    game.sounds.play(Sfx.diceShake);
  }

  /// Elige CHO o HAN (solo con el cubilete abajo).
  void choose(ChohanSide s) {
    if (phase != ChohanPhase.apostando) return;
    side = s;
    game.sounds.play(Sfx.chipsHandle, volume: 0.7);
  }

  void reveal() {
    final s = side;
    if (phase != ChohanPhase.apostando || s == null) return;
    final round = chohan.bet(s, bets.value);
    if (round == null) {
      message = 'NO TE LLEGA PARA ESA APUESTA';
      return;
    }
    lastRound = round;
    counter.hidden = round.payout;
    phase = ChohanPhase.destapando;
    _phaseTime = 0;
    game.sounds.play(Sfx.cardSlide, volume: 0.6);
  }

  @override
  void update(double dt) {
    _t += dt;
    _phaseTime += dt;
    if (phase == ChohanPhase.agitando && _phaseTime >= shakeTime) {
      phase = ChohanPhase.apostando;
      _phaseTime = 0;
      message = 'ELIGE: ¿CHO O HAN?';
      game.sounds.play(Sfx.cubilete);
    } else if (phase == ChohanPhase.destapando && _phaseTime >= liftTime) {
      phase = ChohanPhase.libre;
      _phaseTime = 0;
      if (counter.hidden > 0) {
        game.celebrate(counter.hidden, lastRound?.bet ?? counter.hidden);
        counter.hidden = 0;
      }
      final round = lastRound;
      if (round != null) {
        game.recordRound(
          RoundEvent(GameId.chohan, wagered: round.bet, payout: round.payout),
        );
      }
    }

    bets.enabled = phase == ChohanPhase.libre || phase == ChohanPhase.apostando;
    switch (phase) {
      case ChohanPhase.libre:
        _main.label = lastRound == null ? 'AGITAR EL CUBILETE' : 'OTRA RONDA';
        _main.enabled = bets.value > 0;
      case ChohanPhase.agitando:
        _main.label = 'AGITANDO...';
        _main.enabled = false;
      case ChohanPhase.apostando:
        _main.label = side == null
            ? 'ELIGE CHO O HAN'
            : '¡SHOBU! DESTAPAR (${side!.label})';
        _main.enabled = side != null && bets.value > 0;
      case ChohanPhase.destapando:
        _main.label = 'DESTAPANDO...';
        _main.enabled = false;
    }
  }

  double get time => _t;
}

/// Zona táctil grande para apostar a CHO o a HAN.
class _SideArea extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  _SideArea(this.s, this.side) : super(priority: 1);

  final ChohanScene s;
  final ChohanSide side;

  late final _kanji = PixelFont.title(
    color: side == ChohanSide.cho ? Palette.ink : Palette.paper,
    size: 32,
  );
  late final _label = PixelFont.body(
    color: side == ChohanSide.cho ? Palette.ink : Palette.paper,
  );
  final _bet = PixelFont.body(color: Palette.goldLight);

  @override
  Future<void> onLoad() async {
    final i = side.index;
    position = Vector2(s.x0 + 4 + i * 120, s.top + 266);
    size = Vector2(112, 80);
  }

  @override
  void onTapDown(TapDownEvent event) => s.choose(side);

  @override
  void render(Canvas c) {
    final cho = side == ChohanSide.cho;
    final chosen = s.side == side;
    final round = s.revealed ? s.lastRound : null;
    final winner = round != null && round.roll.side == side;
    final active = s.phase == ChohanPhase.apostando;
    final blink = (s.time * 3).floor().isEven;

    final border = chosen || (winner && blink)
        ? Palette.gold
        : (active ? Palette.goldDark : Palette.ink);
    Px.rect(c, 0, 0, size.x, size.y, border);
    Px.rect(c, 2, 2, size.x - 4, size.y - 4, Palette.ink);
    Px.rect(
      c,
      3,
      3,
      size.x - 6,
      size.y - 6,
      cho ? Palette.paper : Palette.lantern,
    );
    Px.rect(
      c,
      3,
      3,
      size.x - 6,
      1,
      cho ? Palette.goldLight : Palette.lanternGlow,
    );
    _kanji.render(
      c,
      side.kanji,
      Vector2(size.x / 2, 26),
      anchor: Anchor.center,
    );
    _label.render(
      c,
      '${side.label} · ${side.meaning}',
      Vector2(size.x / 2, 54),
      anchor: Anchor.center,
    );

    // Ficha con la apuesta, si es la elegida.
    final bet = chosen && s.phase != ChohanPhase.libre
        ? s.bets.value
        : (round != null && round.side == side ? round.bet : 0);
    if (bet > 0) {
      Px.box(
        c,
        14,
        63,
        size.x - 28,
        13,
        fill: Palette.ink,
        border: Palette.gold,
      );
      Px.coin(c, 17, 66);
      _bet.render(
        c,
        formatChips(bet),
        Vector2(size.x - 18, 70),
        anchor: Anchor.centerRight,
      );
    }
  }
}

/// Fondo, tapete (盆茣蓙), cubilete, dados, mensaje e historial.
class _Table extends Component with HasGameReference<BakutoGame> {
  _Table(this.s) : super(priority: -10);

  final ChohanScene s;
  final _kanji = PixelFont.title(color: Palette.lantern);
  final _title = PixelFont.title(color: Palette.goldLight);
  final _text = PixelFont.body();
  final _dim = PixelFont.body(color: Palette.grey);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _red = PixelFont.body(color: Palette.lanternGlow);
  final _histCho = PixelFont.title(color: Palette.ink);
  final _histHan = PixelFont.title(color: Palette.paper);

  @override
  void render(Canvas c) {
    final w = game.size.x;
    final top = s.top;
    final x0 = s.x0;
    final cx = x0 + 120;
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);
    // Tablas del suelo.
    for (var y = top + 30.0; y < game.size.y; y += 16) {
      Px.rect(c, 0, y, w, 1, Palette.ink);
    }

    // Tapete blanco sobre tatami.
    const matY = 30.0;
    const matH = 168.0;
    Px.rect(c, x0 + 6, top + matY, 228, matH, Palette.wood);
    Px.rect(c, x0 + 8, top + matY + 2, 224, matH - 4, Palette.goldDark);
    Px.rect(c, x0 + 10, top + matY + 4, 220, matH - 8, Palette.paper);
    for (var x = x0 + 18.0; x < x0 + 228; x += 16) {
      Px.rect(c, x, top + matY + 4, 1, matH - 8, Palette.greyLight);
    }
    _kanji.render(
      c,
      '丁',
      Vector2(x0 + 30, top + matY + 18),
      anchor: Anchor.center,
    );
    _kanji.render(
      c,
      '半',
      Vector2(x0 + 210, top + matY + 18),
      anchor: Anchor.center,
    );

    // Sombra del cubilete en el tapete.
    final groundY = top + 152;
    final lift = s.cupLift;
    final shadowW = (78 - lift * 0.5).round();
    Px.rect(c, cx - shadowW / 2, groundY + 1, shadowW, 3, Palette.greyLight);

    // Dados.
    final round = s.lastRound;
    if (s.diceVisible && round != null) {
      _die(c, cx - 28, groundY - 24, round.roll.a);
      _die(c, cx + 4, groundY - 24, round.roll.b);
    }

    // Cubilete (boca abajo): más ancho abajo, con bandas de mimbre.
    final shake = s.cupShake;
    _cup(c, cx + shake.x, groundY - lift + shake.y);

    // Mensaje o resultado.
    final my = top + 210;
    if (s.revealed && round != null) {
      final roll = round.roll;
      _title.render(
        c,
        roll.side.kanji,
        Vector2(x0 + 26, my + 6),
        anchor: Anchor.center,
      );
      _text.render(
        c,
        '${roll.a} + ${roll.b} = ${roll.sum} · ${roll.side.label}'
        '${roll.doubles ? ' (DOBLES)' : ''}',
        Vector2(x0 + 40, my),
        anchor: Anchor.centerLeft,
      );
      if (round.won) {
        _gold.render(
          c,
          'GANAS ${formatChips(round.net)} (COMISIÓN ${round.commission})',
          Vector2(x0 + 40, my + 12),
          anchor: Anchor.centerLeft,
        );
      } else {
        _red.render(
          c,
          'PIERDES ${formatChips(round.bet)}',
          Vector2(x0 + 40, my + 12),
          anchor: Anchor.centerLeft,
        );
      }
    } else {
      _text.render(c, s.message, Vector2(cx, my + 6), anchor: Anchor.center);
    }

    // Historial: últimas tiradas, la más nueva a la derecha.
    final hy = top + 236;
    _dim.render(c, 'ÚLTIMAS', Vector2(x0 + 6, hy), anchor: Anchor.centerLeft);
    _dim.render(
      c,
      'CHO ${s.chohan.cho} · HAN ${s.chohan.han}',
      Vector2(x0 + 234, hy),
      anchor: Anchor.centerRight,
    );
    final hist = s.chohan.history;
    // Mientras se destapa, la última aún no cuenta.
    final shown = s.phase == ChohanPhase.destapando
        ? hist.sublist(0, hist.length - 1)
        : hist;
    for (var i = 0; i < ChohanGame.historyLength; i++) {
      final bx = x0 + 6 + i * 19.0;
      final by = hy + 6;
      final k = i - (ChohanGame.historyLength - shown.length);
      if (k < 0) {
        Px.rect(c, bx, by, 18, 18, Palette.wood);
        continue;
      }
      final cho = shown[k].side == ChohanSide.cho;
      Px.box(c, bx, by, 18, 18, fill: cho ? Palette.paper : Palette.lantern);
      (cho ? _histCho : _histHan).render(
        c,
        shown[k].side.kanji,
        Vector2(bx + 9, by + 9),
        anchor: Anchor.center,
      );
    }

    _dim.render(
      c,
      'RTP 97,5 % · COMISIÓN DEL 5 % AL GANAR',
      Vector2(w / 2, top + 456),
      anchor: Anchor.center,
    );
    _dim.render(
      c,
      'CHO = PAR · HAN = IMPAR · SIN DINERO REAL',
      Vector2(w / 2, top + 468),
      anchor: Anchor.center,
    );
  }

  /// Cubilete de mimbre de 78 px de ancho abajo y 56 de alto; [bottom] es la
  /// línea de la boca.
  void _cup(Canvas c, double cx, double bottom) {
    const h = 56;
    for (var i = 0; i < h; i++) {
      final half = (28 + 10 * i / h).round();
      final y = bottom - h + i;
      Px.rect(c, cx - half - 1, y, 2 * half + 2, 1, Palette.ink);
      final band = i % 10 < 2;
      Px.rect(
        c,
        cx - half,
        y,
        2 * half,
        1,
        band ? Palette.wood : Palette.woodLight,
      );
      // Brillo a la izquierda.
      if (!band) Px.rect(c, cx - half + 4, y, 3, 1, Palette.gold);
    }
    Px.rect(c, cx - 29, bottom - h - 1, 58, 2, Palette.ink);
    Px.rect(c, cx - 39, bottom - 4, 78, 4, Palette.woodDark);
  }

  /// Dado de 24×24; el uno es rojo y grande, como en los dados japoneses.
  void _die(Canvas c, double x, double y, int n) {
    Px.box(c, x, y, 24, 24, fill: Palette.paper, highlight: Palette.goldLight);
    Px.rect(c, x + 1, y + 22, 22, 1, Palette.greyLight);
    if (n == 1) {
      Px.disc(c, x + 12, y + 12, 5, Palette.lantern);
      return;
    }
    const pos = {
      2: [(0, 0), (2, 2)],
      3: [(0, 0), (1, 1), (2, 2)],
      4: [(0, 0), (2, 0), (0, 2), (2, 2)],
      5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
      6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)],
    };
    for (final (px, py) in pos[n]!) {
      Px.rect(c, x + 4 + px * 6, y + 4 + py * 6, 4, 4, Palette.ink);
    }
  }
}
