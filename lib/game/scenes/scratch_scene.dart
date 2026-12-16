import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/scratch/scratch_card.dart';
import '../bakuto_game.dart';
import '../ui/bet_selector.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';
import '../ui/slot_art.dart';

/// Rasca y gana: se compra un boleto y se rasca con el dedo. La capa se borra
/// por bloques de 4×4 píxeles.
class ScratchScene extends Component with HasGameReference<BakutoGame> {
  ScratchScene({this.random});

  final math.Random? random;

  late final ScratchGame scratch = ScratchGame(game.wallet, random: random);

  static const double cell = 56;
  static const int block = 4;
  static const int blocksPerSide = 3 * 56 ~/ block; // 42
  static const double brush = 7; // radio del "dedo"

  /// Bloques aún cubiertos (1) o ya rascados (0).
  final Uint8List mask = Uint8List(blocksPerSide * blocksPerSide);

  /// Casillas ya descubiertas.
  final List<bool> open = List.filled(9, false);

  ScratchTicket? ticket;
  bool get finished => ticket != null && open.every((o) => o);
  bool get scratching => ticket != null && !finished;

  late double top;
  late double x0;
  late final ChipCounter counter;
  late final BetSelector prices;
  late final PixelButton _main;
  double _lastSound = -1;
  double _t = 0;

  double get areaX => x0 + 36;
  double get areaY => top + 112;

  @override
  Future<void> onLoad() async {
    top = game.safeTop;
    x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();
    mask.fillRange(0, mask.length, 1);

    add(_Ticket(this));
    add(_ScratchArea(this));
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
    prices = BetSelector(
      steps: ScratchGame.prices,
      label: 'PRECIO',
      position: Vector2(x0 + 4, top + 392),
    );
    add(prices);
    _main = PixelButton(
      label: 'COMPRAR BOLETO',
      size: Vector2(232, 24),
      position: Vector2(x0 + 4, top + 420),
      sound: null,
      onPressed: press,
    );
    add(_main);
  }

  /// COMPRAR (u OTRO BOLETO) o, mientras se rasca, DESCUBRIR TODO.
  void press() {
    if (scratching) {
      revealAll();
    } else {
      buy();
    }
  }

  void buy() {
    final t = scratch.buy(prices.value);
    if (t == null) return;
    ticket = t;
    _recorded = false;
    counter.hidden = t.win;
    mask.fillRange(0, mask.length, 1);
    open.fillRange(0, 9, false);
    game.sounds.play(Sfx.cardShove, volume: 0.6);
  }

  void revealAll() {
    for (var i = 0; i < 9; i++) {
      _openCell(i);
    }
    _checkDone();
  }

  /// Rasca a lo largo del trazo de [from] a [to] (coordenadas de pantalla).
  void scratchLine(Offset from, Offset to) {
    if (!scratching) return;
    final d = (to - from).distance;
    final steps = math.max(1, (d / 2).ceil());
    var touched = false;
    for (var k = 0; k <= steps; k++) {
      final p = Offset.lerp(from, to, k / steps)!;
      touched |= _dab(p);
    }
    if (touched) {
      if (_t - _lastSound > 0.15) {
        _lastSound = _t;
        game.sounds.play(Sfx.rascar, volume: 0.5);
      }
      _checkCells();
    }
  }

  /// Borra los bloques bajo un círculo del pincel. `true` si borró alguno.
  bool _dab(Offset p) {
    final lx = p.dx - areaX;
    final ly = p.dy - areaY;
    var any = false;
    final r = brush / block;
    final cx = lx / block;
    final cy = ly / block;
    for (var by = (cy - r).floor(); by <= (cy + r).ceil(); by++) {
      if (by < 0 || by >= blocksPerSide) continue;
      for (var bx = (cx - r).floor(); bx <= (cx + r).ceil(); bx++) {
        if (bx < 0 || bx >= blocksPerSide) continue;
        final dx = bx + 0.5 - cx;
        final dy = by + 0.5 - cy;
        if (dx * dx + dy * dy > r * r) continue;
        final i = by * blocksPerSide + bx;
        if (mask[i] == 1) {
          mask[i] = 0;
          any = true;
        }
      }
    }
    return any;
  }

  /// Una casilla con más del 55 % rascado se descubre entera.
  void _checkCells() {
    const per = blocksPerSide ~/ 3; // 14 bloques por casilla
    for (var c = 0; c < 9; c++) {
      if (open[c]) continue;
      final bx0 = (c % 3) * per;
      final by0 = (c ~/ 3) * per;
      var cleared = 0;
      for (var y = by0; y < by0 + per; y++) {
        for (var x = bx0; x < bx0 + per; x++) {
          if (mask[y * blocksPerSide + x] == 0) cleared++;
        }
      }
      if (cleared > per * per * 0.55) _openCell(c);
    }
    _checkDone();
  }

  void _openCell(int c) {
    if (open[c]) return;
    open[c] = true;
    const per = blocksPerSide ~/ 3;
    final bx0 = (c % 3) * per;
    final by0 = (c ~/ 3) * per;
    for (var y = by0; y < by0 + per; y++) {
      for (var x = bx0; x < bx0 + per; x++) {
        mask[y * blocksPerSide + x] = 0;
      }
    }
  }

  /// La ronda del boleto actual ya está apuntada en las estadísticas.
  bool _recorded = false;

  void _checkDone() {
    final t = ticket;
    if (finished && t != null && !_recorded) {
      _recorded = true;
      game.recordRound(
        RoundEvent(GameId.scratch, wagered: t.price, payout: t.win),
      );
    }
    // Al descubrir la última casilla se enseña el premio en el contador.
    if (finished && counter.hidden > 0) {
      game.celebrate(counter.hidden, ticket!.price);
      counter.hidden = 0;
    }
  }

  @override
  void update(double dt) {
    _t += dt;
    prices.enabled = !scratching;
    _main.label = scratching
        ? 'DESCUBRIR TODO'
        : (ticket == null ? 'COMPRAR BOLETO' : 'OTRO BOLETO');
    _main.enabled = scratching || prices.value > 0;
  }
}

/// Recibe el dedo sobre la zona de rascar.
class _ScratchArea extends PositionComponent with DragCallbacks, TapCallbacks {
  _ScratchArea(this.s) : super(priority: 2);

  final ScratchScene s;
  Offset? _last;

  @override
  Future<void> onLoad() async {
    position = Vector2(s.areaX, s.areaY);
    size = Vector2.all(3 * ScratchScene.cell);
  }

  Offset _abs(Vector2 local) =>
      Offset(local.x + position.x, local.y + position.y);

  @override
  void onTapDown(TapDownEvent event) {
    final p = _abs(event.localPosition);
    s.scratchLine(p, p);
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _last = _abs(event.localPosition);
    s.scratchLine(_last!, _last!);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    final p = _abs(event.localEndPosition);
    s.scratchLine(_last ?? p, p);
    _last = p;
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _last = null;
  }
}

/// El boleto: leyenda de premios, símbolos, capa para rascar y resultado.
class _Ticket extends Component with HasGameReference<BakutoGame> {
  _Ticket(this.s) : super(priority: -10);

  final ScratchScene s;
  final _kanji = PixelFont.title(color: Palette.lantern);
  final _title = PixelFont.title(color: Palette.goldLight);
  final _text = PixelFont.body(color: Palette.ink);
  final _dim = PixelFont.body(color: Palette.grey);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _foil = PixelFont.body(color: Palette.grey);
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final w = game.size.x;
    final top = s.top;
    final x0 = s.x0;
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);

    // Papel del boleto.
    final tx = x0 + 12;
    final ty = top + 28;
    Px.box(
      c,
      tx,
      ty,
      216,
      350,
      fill: Palette.paper,
      border: Palette.ink,
      highlight: Palette.goldLight,
    );
    Px.rect(c, tx + 3, ty + 3, 210, 1, Palette.lantern);
    Px.rect(c, tx + 3, ty + 346, 210, 1, Palette.lantern);
    _kanji.render(c, '福', Vector2(tx + 14, ty + 12), anchor: Anchor.center);
    _kanji.render(c, '福', Vector2(tx + 202, ty + 12), anchor: Anchor.center);
    _text.render(
      c,
      'TRES IGUALES GANAN',
      Vector2(w / 2, ty + 12),
      anchor: Anchor.center,
    );

    // Leyenda: 3 columnas × 2 filas.
    for (final (k, p) in ScratchGame.prizes.indexed) {
      final lx = tx + 8 + (k % 3) * 68.0;
      final ly = ty + 24 + (k ~/ 3) * 28.0;
      SlotArt.draw(c, p.symbol, lx, ly);
      _text.render(
        c,
        '×${p.multiplier}',
        Vector2(lx + 28, ly + 12),
        anchor: Anchor.centerLeft,
      );
    }

    // Casillas.
    final ax = s.areaX;
    final ay = s.areaY;
    const cell = ScratchScene.cell;
    Px.rect(c, ax - 2, ay - 2, 3 * cell + 4, 3 * cell + 4, Palette.goldDark);
    final t = s.ticket;
    final winners = s.finished ? (t?.winningCells ?? const []) : const <int>[];
    final blink = (_t * 3).floor().isEven;
    for (var i = 0; i < 9; i++) {
      final cx = ax + (i % 3) * cell;
      final cy = ay + (i ~/ 3) * cell;
      final lit = winners.contains(i) && blink;
      Px.rect(c, cx, cy, cell, cell, lit ? Palette.gold : Palette.paper);
      Px.rect(c, cx, cy, cell, 1, Palette.goldDark);
      Px.rect(c, cx, cy, 1, cell, Palette.goldDark);
      if (t != null) {
        SlotArt.draw(c, t.cells[i], cx + 16, cy + 16);
      }
    }

    // Capa plateada: por filas, uniendo bloques seguidos.
    const b = ScratchScene.block;
    const n = ScratchScene.blocksPerSide;
    for (var by = 0; by < n; by++) {
      var start = -1;
      for (var bx = 0; bx <= n; bx++) {
        final on = bx < n && s.mask[by * n + bx] == 1;
        if (on && start < 0) start = bx;
        if (!on && start >= 0) {
          Px.rect(
            c,
            ax + start * b,
            ay + by * b,
            (bx - start) * b,
            b,
            Palette.greyLight,
          );
          start = -1;
        }
      }
    }
    // Brillo de la capa: puntos en los bloques que quedan.
    for (var by = 1; by < n; by += 3) {
      for (var bx = (by ~/ 3).isEven ? 1 : 2; bx < n; bx += 3) {
        if (s.mask[by * n + bx] == 1) {
          Px.rect(c, ax + bx * b + 1, ay + by * b + 1, 2, 2, Palette.grey);
        }
      }
    }
    if (t == null) {
      Px.box(c, ax + 24, ay + 70, 3 * cell - 48, 28, fill: Palette.paper);
      _foil.render(
        c,
        'COMPRA UN BOLETO',
        Vector2(ax + 1.5 * cell, ay + 84),
        anchor: Anchor.center,
      );
    } else if (!s.open.any((o) => o)) {
      Px.box(c, ax + 34, ay + 74, 3 * cell - 68, 20, fill: Palette.paper);
      _foil.render(
        c,
        'RASCA AQUÍ',
        Vector2(ax + 1.5 * cell, ay + 84),
        anchor: Anchor.center,
      );
    }

    // Resultado.
    final ry = ay + 3 * cell + 22;
    if (t != null && s.finished) {
      if (t.win > 0) {
        Px.box(
          c,
          tx + 20,
          ry - 10,
          176,
          36,
          fill: Palette.lantern,
          border: Palette.goldDark,
        );
        _title.render(c, '¡PREMIO!', Vector2(w / 2, ry), anchor: Anchor.center);
        _gold.render(
          c,
          'GANAS ${formatChips(t.win)}',
          Vector2(w / 2, ry + 16),
          anchor: Anchor.center,
        );
      } else {
        _text.render(
          c,
          'SIN PREMIO. ¡OTRA VEZ SERÁ!',
          Vector2(w / 2, ry),
          anchor: Anchor.center,
        );
      }
    } else if (t != null) {
      _text.render(
        c,
        'BOLETO DE ${formatChips(t.price)}',
        Vector2(w / 2, ry),
        anchor: Anchor.center,
      );
    } else {
      _text.render(
        c,
        'ELIGE EL PRECIO Y COMPRA',
        Vector2(w / 2, ry),
        anchor: Anchor.center,
      );
    }

    _dim.render(
      c,
      'RTP 89 % · 45 % DE BOLETOS CON PREMIO',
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
}
