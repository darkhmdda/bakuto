import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/keno/keno.dart';
import '../bakuto_game.dart';
import '../ui/bet_selector.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

enum KenoPhase { marcando, sorteando, fin }

/// Keno: se marcan de 1 a 10 números, salen 20 bolas de 80 y se cobra según
/// los aciertos.
class KenoScene extends Component with HasGameReference<BakutoGame> {
  KenoScene({this.random});

  final math.Random? random;

  late final KenoGame keno = KenoGame(game.wallet, random: random);

  /// Segundos entre bola y bola.
  static const double ballTime = 0.12;

  static const int cols = 10;
  static const double cellW = 23;
  static const double cellH = 19;

  KenoPhase phase = KenoPhase.marcando;
  KenoRound? round;

  /// Bolas de [round] ya enseñadas.
  int shownBalls = 0;
  String message = 'MARCA DE 1 A 10 NÚMEROS';

  late double top;
  late double x0;
  late final ChipCounter counter;
  late final BetSelector bets;
  late final PixelButton _main;
  late final PixelButton _quick;
  late final PixelButton _clear;
  double _phaseTime = 0;
  double _t = 0;

  double get time => _t;
  double get gridX => x0 + 5;
  double get gridY => top + 40;

  /// Bolas a la vista, en orden de salida.
  List<int> get shownDrawn =>
      round == null ? const [] : round!.drawn.take(shownBalls).toList();

  int get shownHits => shownDrawn.where((n) => keno.picks.contains(n)).length;

  @override
  Future<void> onLoad() async {
    top = game.safeTop;
    x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();

    add(_Board(this));
    add(_Grid(this));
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
    _quick = PixelButton(
      label: 'AL AZAR',
      size: Vector2(114, 20),
      position: Vector2(x0 + 4, top + 364),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: quickPick,
    );
    add(_quick);
    _clear = PixelButton(
      label: 'BORRAR',
      size: Vector2(114, 20),
      position: Vector2(x0 + 122, top + 364),
      color: Palette.wood,
      onPressed: clear,
    );
    add(_clear);
    bets = BetSelector(steps: Keno.bets, position: Vector2(x0 + 4, top + 392));
    add(bets);
    _main = PixelButton(
      label: 'JUGAR',
      size: Vector2(232, 24),
      position: Vector2(x0 + 4, top + 420),
      sound: null,
      onPressed: press,
    );
    add(_main);
  }

  bool get _canEdit => phase != KenoPhase.sorteando;

  /// Al tocar las casillas tras una partida, se limpia el resultado.
  void _leaveResult() {
    if (phase == KenoPhase.fin) {
      phase = KenoPhase.marcando;
      round = null;
      shownBalls = 0;
    }
  }

  void tapNumber(int n) {
    if (!_canEdit) return;
    _leaveResult();
    if (keno.toggle(n)) {
      game.sounds.play(Sfx.click, volume: 0.5);
      message = keno.picks.isEmpty ? 'MARCA DE 1 A 10 NÚMEROS' : '';
    } else {
      message = 'COMO MUCHO 10 NÚMEROS';
    }
  }

  void quickPick() {
    if (!_canEdit) return;
    _leaveResult();
    keno.quickPick(keno.picks.isEmpty ? 5 : keno.picks.length);
    message = '';
  }

  void clear() {
    if (!_canEdit) return;
    _leaveResult();
    keno.clear();
    message = 'MARCA DE 1 A 10 NÚMEROS';
  }

  /// JUGAR o, durante el sorteo, MOSTRAR TODO.
  void press() {
    if (phase == KenoPhase.sorteando) {
      shownBalls = Keno.draws;
      _phaseTime = Keno.draws * ballTime;
      return;
    }
    final r = keno.play(bets.value);
    if (r == null) {
      message = keno.picks.isEmpty
          ? 'PRIMERO MARCA NÚMEROS'
          : 'NO TE LLEGA PARA ESA APUESTA';
      return;
    }
    round = r;
    shownBalls = 0;
    counter.hidden = r.win;
    phase = KenoPhase.sorteando;
    _phaseTime = 0;
    message = '';
    game.sounds.play(Sfx.diceShake, volume: 0.6);
  }

  @override
  void update(double dt) {
    _t += dt;
    _phaseTime += dt;
    final r = round;
    if (phase == KenoPhase.sorteando && r != null) {
      final due = math.min(Keno.draws, (_phaseTime / ballTime).floor());
      while (shownBalls < due) {
        final ball = r.drawn[shownBalls];
        shownBalls++;
        if (keno.picks.contains(ball)) {
          game.sounds.play(Sfx.acierto, volume: 0.7);
        } else {
          game.sounds.play(Sfx.bola, volume: 0.5);
        }
      }
      if (_phaseTime >= (Keno.draws + 3) * ballTime) {
        phase = KenoPhase.fin;
        if (counter.hidden > 0) {
          game.celebrate(counter.hidden, r.bet);
          counter.hidden = 0;
        }
        game.recordRound(
          RoundEvent(GameId.keno, wagered: r.bet, payout: r.win),
        );
      }
    }
    final editing = _canEdit;
    bets.enabled = editing;
    _quick.enabled = editing;
    _clear.enabled = editing && keno.picks.isNotEmpty;
    switch (phase) {
      case KenoPhase.sorteando:
        _main.label = 'MOSTRAR TODO';
        _main.enabled = true;
      case KenoPhase.marcando:
      case KenoPhase.fin:
        _main.label = phase == KenoPhase.fin ? 'JUGAR OTRA' : 'JUGAR';
        _main.enabled = keno.picks.isNotEmpty && bets.value > 0;
    }
  }
}

/// El tablero de 80 números: recibe los toques y pinta cada casilla.
class _Grid extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  _Grid(this.s) : super(priority: 1);

  final KenoScene s;
  final _num = PixelFont.body(color: Palette.greyLight);
  final _ink = PixelFont.body(color: Palette.ink);
  final _goldText = PixelFont.body(color: Palette.goldLight);

  @override
  Future<void> onLoad() async {
    position = Vector2(s.gridX, s.gridY);
    size = Vector2(KenoScene.cols * KenoScene.cellW, 8 * KenoScene.cellH);
  }

  @override
  void onTapDown(TapDownEvent event) {
    final col = (event.localPosition.x / KenoScene.cellW).floor();
    final row = (event.localPosition.y / KenoScene.cellH).floor();
    if (col < 0 || col >= KenoScene.cols || row < 0 || row >= 8) return;
    s.tapNumber(row * KenoScene.cols + col + 1);
  }

  @override
  void render(Canvas c) {
    const w = KenoScene.cellW;
    const h = KenoScene.cellH;
    Px.rect(c, -2, -2, size.x + 4, size.y + 4, Palette.goldDark);
    Px.rect(c, -1, -1, size.x + 2, size.y + 2, Palette.ink);
    final drawn = s.shownDrawn;
    final last = drawn.isEmpty ? null : drawn.last;
    final blink = (s.time * 4).floor().isEven;
    final sorting = s.phase == KenoPhase.sorteando;
    for (var n = 1; n <= Keno.numbers; n++) {
      final x = ((n - 1) % KenoScene.cols) * w;
      final y = ((n - 1) ~/ KenoScene.cols) * h;
      final picked = s.keno.picks.contains(n);
      final out = drawn.contains(n);
      final Color fill;
      final PixelTextPaint text;
      if (picked && out) {
        fill = sorting && n == last && blink
            ? Palette.goldLight
            : Palette.lantern;
        text = sorting && n == last && blink ? _ink : _goldText;
      } else if (picked) {
        fill = Palette.gold;
        text = _ink;
      } else if (out) {
        fill = Palette.paper;
        text = _ink;
      } else {
        fill = (n - 1) ~/ 40 == 0 ? Palette.nightBlue : Palette.dusk;
        text = _num;
      }
      Px.rect(c, x + 1, y + 1, w - 1, h - 1, fill);
      if (picked && out) {
        // Acierto: marco dorado.
        Px.rect(c, x + 1, y + 1, w - 1, 1, Palette.goldLight);
        Px.rect(c, x + 1, y + h - 1, w - 1, 1, Palette.goldDark);
      }
      text.render(
        c,
        '$n',
        Vector2(x + w / 2 + 0.5, y + h / 2 + 0.5),
        anchor: Anchor.center,
      );
    }
  }
}

/// Fondo, bola que sale, tabla de pagos y textos.
class _Board extends Component with HasGameReference<BakutoGame> {
  _Board(this.s) : super(priority: -10);

  final KenoScene s;
  final _text = PixelFont.body();
  final _dim = PixelFont.body(color: Palette.grey);
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _ink = PixelFont.body(color: Palette.ink);
  final _ball = PixelFont.title(color: Palette.ink);

  @override
  void render(Canvas c) {
    final w = game.size.x;
    final top = s.top;
    final x0 = s.x0;
    Px.rect(c, 0, 0, w, game.size.y, Palette.night);
    Px.rect(c, 0, top + 26, w, 1, Palette.dusk);

    final r = s.round;
    // Línea de estado sobre el tablero.
    final picks = s.keno.picks.length;
    if (s.message.isNotEmpty) {
      _text.render(
        c,
        s.message,
        Vector2(w / 2, top + 32),
        anchor: Anchor.center,
      );
    } else {
      _grey.render(
        c,
        'MARCADOS $picks DE 10',
        Vector2(x0 + 6, top + 32),
        anchor: Anchor.centerLeft,
      );
      if (r != null) {
        _gold.render(
          c,
          'ACIERTOS ${s.shownHits}',
          Vector2(x0 + 234, top + 32),
          anchor: Anchor.centerRight,
        );
      }
    }

    // Bola que acaba de salir y contador de bolas.
    final by = top + 202;
    final drawn = s.shownDrawn;
    if (r != null && drawn.isNotEmpty) {
      final last = drawn.last;
      final hit = s.keno.picks.contains(last);
      Px.disc(c, x0 + 20, by + 10, 13, hit ? Palette.gold : Palette.greyLight);
      Px.disc(c, x0 + 20, by + 10, 11, Palette.paper);
      _ball.render(
        c,
        '$last',
        Vector2(x0 + 20, by + 10),
        anchor: Anchor.center,
      );
      _grey.render(
        c,
        'BOLA ${drawn.length} DE ${Keno.draws}',
        Vector2(x0 + 40, by + 4),
        anchor: Anchor.centerLeft,
      );
      if (s.phase == KenoPhase.fin) {
        final win = r.win;
        (win > 0 ? _gold : _dim).render(
          c,
          win > 0
              ? 'GANAS ${formatChips(win)} (${r.hits.length} DE $picks)'
              : 'SIN PREMIO (${r.hits.length} DE $picks)',
          Vector2(x0 + 40, by + 16),
          anchor: Anchor.centerLeft,
        );
      }
    } else {
      _dim.render(
        c,
        'SALEN 20 BOLAS DE 80',
        Vector2(w / 2, by + 10),
        anchor: Anchor.center,
      );
    }

    // Tabla de pagos para los números marcados.
    final py = top + 228;
    Px.box(
      c,
      x0 + 4,
      py,
      232,
      128,
      fill: Palette.nightBlue,
      highlight: Palette.dusk,
    );
    if (picks == 0) {
      _dim.render(
        c,
        'LA TABLA DE PAGOS SALE AL MARCAR',
        Vector2(w / 2, py + 64),
        anchor: Anchor.center,
      );
    } else {
      final rtp = (Keno.rtp(picks) * 1000).round() / 10;
      _gold.render(
        c,
        'PAGOS CON $picks MARCADOS',
        Vector2(x0 + 10, py + 9),
        anchor: Anchor.centerLeft,
      );
      _dim.render(
        c,
        'RTP ${rtp.toStringAsFixed(1).replaceAll('.', ',')} %',
        Vector2(x0 + 230, py + 9),
        anchor: Anchor.centerRight,
      );
      _dim.render(
        c,
        'ACIERTOS',
        Vector2(x0 + 10, py + 22),
        anchor: Anchor.centerLeft,
      );
      _dim.render(
        c,
        'PAGA',
        Vector2(x0 + 230, py + 22),
        anchor: Anchor.centerRight,
      );
      final rows = Keno.paytable[picks]!.entries.toList()
        ..sort((a, b) => b.key.compareTo(a.key));
      final current = s.phase == KenoPhase.fin && r != null
          ? r.hits.length
          : null;
      for (final (i, e) in rows.indexed) {
        final ry = py + 34 + i * 13.0;
        final lit = e.key == current;
        if (lit) Px.rect(c, x0 + 6, ry - 6, 228, 12, Palette.gold);
        final t = lit ? _ink : _text;
        t.render(
          c,
          '${e.key} DE $picks',
          Vector2(x0 + 10, ry),
          anchor: Anchor.centerLeft,
        );
        t.render(
          c,
          '×${_mult(e.value)}',
          Vector2(x0 + 230, ry),
          anchor: Anchor.centerRight,
        );
      }
    }

    _dim.render(
      c,
      'RTP DE 87,5 % A 91,7 % SEGÚN MARCADOS',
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

  /// Décimas a texto: 35 → "3,5", 1500 → "150", 800000 → "80.000".
  static String _mult(int tenths) {
    final whole = formatChips(tenths ~/ 10);
    return tenths % 10 == 0 ? whole : '$whole,${tenths % 10}';
  }
}
