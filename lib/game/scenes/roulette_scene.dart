import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/services.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/roulette/roulette.dart';
import '../bakuto_game.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';
import '../ui/roulette_wheel.dart';

/// Ruleta: tapete táctil para apostar y una rueda que gira encima.
class RouletteScene extends Component with HasGameReference<BakutoGame> {
  /// [random] solo para pruebas y capturas: en el juego, azar seguro.
  RouletteScene({this.random});

  final math.Random? random;

  static const chipValues = [10, 50, 100, 500];
  static const double cellW = 52;
  static const double cellH = 22;
  static const double zeroH = 18;
  static const double edge =
      6; // margen del borde que cuenta como "entre casillas"

  /// Una mesa por variante: cada una guarda su historial.
  final Map<RouletteVariant, RouletteTable> _tables = {};
  late RouletteTable table;
  final Map<RouletteVariant, WheelFrames> _wheels = {};
  int chip = 10;

  /// Última tirada (para resaltar el número y las apuestas ganadoras).
  RouletteSpin? last;

  /// Apuesta tocada hace poco (se enseña su nombre un momento).
  String? _flashBet;
  double _flashT = 0;

  late double top;
  late double x0;
  late final ChipCounter counter;
  late final PixelButton _variant;
  late final PixelButton _spinButton;
  late final PixelButton _repeat;
  late final PixelButton _undo;
  late final PixelButton _clear;
  late final WheelOverlay overlay;
  late final StatsOverlay stats;

  double get gridX => x0 + 76;
  double get gridY => top + 46 + zeroH + 2;
  RouletteVariant get variant => table.variant;
  WheelFrames get wheel => _wheels[variant]!;

  @override
  Future<void> onLoad() async {
    top = game.safeTop;
    x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();
    for (final v in RouletteVariant.values) {
      _tables[v] = RouletteTable(game.wallet, variant: v, random: random);
    }
    table = _tables[RouletteVariant.european]!;
    final wheels = await Future.wait([
      for (final v in RouletteVariant.values) WheelFrames.build(v),
    ]);
    for (final w in wheels) {
      _wheels[w.variant] = w;
    }

    add(_Felt(this));
    add(_BetArea(this));
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(52, 16),
        position: Vector2(x0 + 4, top + 6),
        color: Palette.wood,
        onPressed: () {
          if (!overlay.visible) game.goBack();
        },
      ),
    );
    _variant = PixelButton(
      label: '',
      size: Vector2(76, 16),
      position: Vector2(x0 + 60, top + 6),
      color: Palette.wood,
      onPressed: () => useVariant(
        variant == RouletteVariant.european
            ? RouletteVariant.american
            : RouletteVariant.european,
      ),
    );
    counter = ChipCounter(position: Vector2(x0 + 140, top + 6));
    addAll([_variant, counter]);

    for (final (i, v) in chipValues.indexed) {
      add(_ChipButton(this, v, Vector2(x0 + 6 + i * 26, top + 392)));
    }
    _undo = PixelButton(
      label: 'DESHACER',
      size: Vector2(64, 22),
      position: Vector2(x0 + 112, top + 392),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: () => table.undo(),
    );
    _clear = PixelButton(
      label: 'BORRAR',
      size: Vector2(56, 22),
      position: Vector2(x0 + 180, top + 392),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: table.clear,
    );
    _repeat = PixelButton(
      label: 'REPETIR',
      size: Vector2(60, 24),
      position: Vector2(x0 + 4, top + 420),
      color: Palette.wood,
      sound: Sfx.chipsStack,
      onPressed: () => table.repeat(),
    );
    _spinButton = PixelButton(
      label: 'GIRAR',
      size: Vector2(112, 24),
      position: Vector2(x0 + 68, top + 420),
      sound: null,
      onPressed: spin,
    );
    final info = PixelButton(
      label: 'INFO',
      size: Vector2(52, 24),
      position: Vector2(x0 + 184, top + 420),
      color: Palette.wood,
      onPressed: () => stats.visible = true,
    );
    addAll([_undo, _clear, _repeat, _spinButton, info]);

    overlay = WheelOverlay(this);
    stats = StatsOverlay(this);
    addAll([overlay, stats]);
  }

  /// Cambia de mesa (solo con el tapete vacío).
  void useVariant(RouletteVariant v) {
    if (table.stakes.isNotEmpty || overlay.visible) return;
    table = _tables[v]!;
    last = null;
  }

  /// Pone la ficha elegida en la apuesta [id].
  void bet(String id) {
    if (overlay.visible) return;
    if (!table.place(id, chip)) return;
    _flashBet = id;
    _flashT = 1.6;
    last = null;
    if (game.settings.vibration) HapticFeedback.selectionClick();
    game.sounds.play(Sfx.click, volume: 0.6);
  }

  /// GIRAR: decide el número ya (y paga), pero no lo enseña hasta que la bola
  /// cae en su casilla.
  void spin() {
    if (overlay.visible) return;
    final s = table.spin();
    if (s == null) return;
    last = s;
    counter.hidden = s.returned;
    overlay.start(s);
    game.sounds.play(Sfx.ruletaGiro, volume: 0.8);
  }

  /// La rueda terminó: se ve el resultado y el saldo real.
  void reveal() {
    counter.hidden = 0;
    final l = last;
    if (l != null) {
      game.celebrate(l.returned, l.wagered);
      game.recordRound(
        RoundEvent(
          GameId.roulette,
          wagered: l.wagered,
          payout: l.returned,
          tags: {if (l.winners.any((b) => b.numbers.length == 1)) 'pleno'},
        ),
      );
    }
  }

  @override
  void update(double dt) {
    _flashT = math.max(0, _flashT - dt);
    final busy = overlay.visible || stats.visible;
    _variant.label = variant.label;
    _variant.enabled = !busy && table.stakes.isEmpty;
    _spinButton.enabled = !busy && table.stakes.isNotEmpty;
    _repeat.enabled = !busy && table.canRepeat;
    _undo.enabled = !busy && table.stakes.isNotEmpty;
    _clear.enabled = _undo.enabled;
  }

  String? get flashLabel {
    final id = _flashBet;
    if (id == null || _flashT <= 0) return null;
    final b = table.bets[id];
    if (b == null) return null;
    return '${b.label} · ${formatChips(table.stakes[id] ?? 0)}';
  }

  // --- Geometría del tapete ---------------------------------------------------

  /// Centro de la casilla del número [n] (1..36).
  Offset cellCenter(int n) {
    final row = (n - 1) ~/ 3;
    final col = (n - 1) % 3;
    return Offset(
      gridX + col * cellW + cellW / 2,
      gridY + row * cellH + cellH / 2,
    );
  }

  /// Centro del cero (o del doble cero) en la fila de arriba.
  Offset zeroCenter(int z) {
    final y = gridY - zeroH / 2 - 2;
    if (variant == RouletteVariant.european) {
      return Offset(gridX + 1.5 * cellW, y);
    }
    return Offset(gridX + (z == 0 ? 0.75 : 2.25) * cellW, y);
  }

  /// Casillas de las apuestas exteriores: (x, y, ancho, alto).
  Rect outsideRect(String id) {
    final evenX = x0 + 4;
    final dozenX = x0 + 40;
    const order = ['falta', 'par', 'rojo', 'negro', 'impar', 'pasa'];
    final i = order.indexOf(id);
    if (i >= 0) {
      return Rect.fromLTWH(evenX, gridY + i * 2 * cellH, 34, 2 * cellH);
    }
    if (id.startsWith('docena:')) {
      final d = int.parse(id.substring(7)) - 1;
      return Rect.fromLTWH(dozenX, gridY + d * 4 * cellH, 34, 4 * cellH);
    }
    if (id.startsWith('columna:')) {
      final c = int.parse(id.substring(8)) - 1;
      return Rect.fromLTWH(
        gridX + c * cellW,
        gridY + 12 * cellH + 2,
        cellW,
        16,
      );
    }
    throw ArgumentError(id);
  }

  /// Dónde se dibujan las fichas de una apuesta.
  Offset anchorOf(String id) {
    if (id.startsWith('docena:') ||
        id.startsWith('columna:') ||
        !id.contains(':')) {
      return outsideRect(id).center;
    }
    final nums = table.bets[id]!.numbers;
    final points = [
      for (final n in nums) isGreen(n) ? zeroCenter(n) : cellCenter(n),
    ];
    var c = points.reduce((a, b) => a + b) / points.length.toDouble();
    if (id.startsWith('calle:') || id.startsWith('seisena:')) {
      c = Offset(gridX, c.dy); // en el borde izquierdo de la fila
    }
    if (id.startsWith('trio:') ||
        id == 'cuadro:0' ||
        (id.startsWith('caballo:') &&
            nums.any(isGreen) &&
            nums.any((n) => !isGreen(n)))) {
      // En la raya entre los ceros y la primera fila. En la americana, los
      // caballos con un cero se corren hacia su cero (0-2 y 00-2 comparten
      // casilla de abajo).
      final american = variant == RouletteVariant.american;
      final mixed = id.startsWith('caballo:');
      final xs = [
        for (final n in nums)
          if (!isGreen(n))
            cellCenter(n).dx
          else if (american && mixed)
            zeroCenter(n).dx,
      ];
      final x = id == 'cuadro:0'
          ? gridX
          : xs.reduce((a, b) => a + b) / xs.length;
      c = Offset(x, gridY - 1);
    }
    return c;
  }

  /// Apuesta que corresponde a tocar el punto [p] del tapete, o `null`.
  String? betAt(Offset p) {
    for (final id in const [
      'falta',
      'par',
      'rojo',
      'negro',
      'impar',
      'pasa',
      'docena:1',
      'docena:2',
      'docena:3',
      'columna:1',
      'columna:2',
      'columna:3',
    ]) {
      if (outsideRect(id).contains(p)) return id;
    }
    final gx = p.dx - gridX;
    final gy = p.dy - gridY;
    if (gx < 0 || gx >= 3 * cellW) return null;
    if (gy < 0 && gy >= -(zeroH + 2)) return _zeroBetAt(gx, gy + zeroH + 2);
    if (gy < 0 || gy >= 12 * cellH) return null;

    final col = gx ~/ cellW;
    final row = gy ~/ cellH;
    final fx = gx - col * cellW;
    final fy = gy - row * cellH;
    final n = row * 3 + col + 1;
    final up = fy < 5 && row > 0;
    final down = fy > cellH - 5 && row < 11;

    // Borde izquierdo de la fila: transversal, o seisena entre dos filas.
    if (col == 0 && fx < edge) {
      if (up) return 'seisena:${3 * (row - 1) + 1}';
      if (down) return 'seisena:${3 * row + 1}';
      return 'calle:${3 * row + 1}';
    }
    final left = fx < edge && col > 0;
    final right = fx > cellW - edge && col < 2;
    final c0 = left ? col - 1 : col;
    final r0 = up ? row - 1 : row;
    if ((left || right) && (up || down)) return 'cuadro:${r0 * 3 + c0 + 1}';
    if (left || right) {
      final a = row * 3 + c0 + 1;
      return 'caballo:$a-${a + 1}';
    }
    if (up || down) {
      final a = r0 * 3 + col + 1;
      return 'caballo:$a-${a + 3}';
    }
    return 'pleno:$n';
  }

  /// Fila de los ceros (y su raya con la primera fila).
  String _zeroBetAt(double gx, double fy) {
    final bottom = fy > zeroH - 4;
    if (variant == RouletteVariant.european) {
      if (!bottom) return 'pleno:0';
      if (gx < edge) return 'cuadro:0';
      final col = gx ~/ cellW;
      final fx = gx - col * cellW;
      if (col < 2 && fx > cellW - edge) {
        return col == 0 ? 'trio:0-1-2' : 'trio:0-2-3';
      }
      if (col > 0 && fx < edge) return col == 1 ? 'trio:0-1-2' : 'trio:0-2-3';
      return 'caballo:0-${col + 1}';
    }
    final half = 1.5 * cellW;
    if (!bottom) {
      if ((gx - half).abs() < edge) return 'caballo:0-00';
      return gx < half ? 'pleno:0' : 'pleno:37';
    }
    if ((gx - cellW).abs() < edge) return 'trio:0-1-2';
    if ((gx - 2 * cellW).abs() < edge) return 'trio:00-2-3';
    if (gx < cellW) return 'caballo:0-1';
    if (gx < half) return 'caballo:0-2';
    if (gx < 2 * cellW) return 'caballo:00-2';
    return 'caballo:00-3';
  }
}

/// Recibe los toques sobre el tapete.
class _BetArea extends PositionComponent with TapCallbacks {
  _BetArea(this.s) : super(priority: 1);

  final RouletteScene s;

  @override
  Future<void> onLoad() async {
    position = Vector2(s.x0, s.gridY - RouletteScene.zeroH - 2);
    size = Vector2(
      kBaseWidth.toDouble(),
      RouletteScene.zeroH + 2 + 12 * RouletteScene.cellH + 20,
    );
  }

  // Al tocar (no al levantar el dedo): la ficha aparece al momento.
  @override
  void onTapDown(TapDownEvent event) {
    final p = event.localPosition + position;
    final id = s.betAt(Offset(p.x, p.y));
    if (id != null) s.bet(id);
  }
}

/// Ficha seleccionable de la fila de abajo.
class _ChipButton extends PositionComponent with TapCallbacks {
  _ChipButton(this.s, this.value, Vector2 position)
    : super(position: position, size: Vector2(24, 22));

  final RouletteScene s;
  final int value;
  final _text = PixelFont.body(color: Palette.ink);

  @override
  void onTapDown(TapDownEvent event) {
    s.chip = value;
    s.game.sounds.play(Sfx.chipsCollide, volume: 0.6);
  }

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final selected = s.chip == value;
    final dy = selected ? 0.0 : 2.0;
    if (selected) Px.rect(c, 0, 20, 24, 2, Palette.goldLight);
    drawChip(c, 12, 10 + dy, 10, value);
    _text.render(
      c,
      value >= 1000 ? '${value ~/ 1000}K' : '$value',
      Vector2(12, 10 + dy),
      anchor: Anchor.center,
    );
  }
}

/// Color de una ficha según su valor.
Color chipColor(int value) => switch (value) {
  >= 500 => Palette.gold,
  >= 100 => Palette.neonCyan,
  >= 50 => Palette.lanternGlow,
  _ => Palette.paper,
};

/// Ficha redonda pixel de radio [r] con borde punteado.
void drawChip(Canvas c, double cx, double cy, int r, int value) {
  Px.disc(c, cx, cy, r, Palette.ink);
  Px.disc(c, cx, cy, r - 1, chipColor(value));
  Px.disc(c, cx, cy, r - 3, Palette.paper);
  for (var i = 0; i < 4; i++) {
    final a = i * math.pi / 2 + math.pi / 4;
    Px.rect(
      c,
      (cx + math.cos(a) * (r - 2)).round() - 1,
      (cy + math.sin(a) * (r - 2)).round() - 1,
      2,
      2,
      Palette.paper,
    );
  }
}

/// Tapete: números, apuestas exteriores, fichas puestas e historial.
class _Felt extends Component with HasGameReference<BakutoGame> {
  _Felt(this.s) : super(priority: -10);

  final RouletteScene s;
  final _num = PixelFont.body(color: Palette.paper);
  final _ink = PixelFont.body(color: Palette.ink);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _dim = PixelFont.body(color: Palette.grey);
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final w = game.size.x;
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);
    final top = s.top;
    final x0 = s.x0;
    const cw = RouletteScene.cellW;
    const ch = RouletteScene.cellH;
    final gx = s.gridX;
    final gy = s.gridY;
    final last = s.last;
    final blink = (_t * 3).floor().isEven;
    final hit = s.overlay.visible ? null : last?.pocket;

    // Tapete verde con barandilla.
    Px.rect(c, 0, top + 24, w, 360, Palette.wood);
    Px.rect(c, 2, top + 26, w - 4, 356, Palette.felt);

    // Historial: últimos 10 números.
    // Mientras gira, el número nuevo aún no se enseña.
    final hist = s.table.recent(11);
    if (!s.overlay.revealed) hist.removeAt(0);
    if (hist.length > 10) hist.removeLast();
    _dim.render(c, 'ÚLTIMOS', Vector2(x0 + 6, top + 32));
    for (var i = 0; i < hist.length; i++) {
      final n = hist[i];
      final x = x0 + 54 + i * 18.0;
      Px.box(
        c,
        x,
        top + 27,
        17,
        12,
        fill: isGreen(n)
            ? Palette.feltDark
            : (isRed(n) ? Palette.lantern : Palette.ink),
        border: i == 0 ? Palette.goldLight : Palette.ink,
      );
      _num.render(
        c,
        pocketLabel(n),
        Vector2(x + 9, top + 33),
        anchor: Anchor.center,
      );
    }

    // Ceros.
    final zy = gy - RouletteScene.zeroH - 2;
    if (s.variant == RouletteVariant.european) {
      _cell(c, gx, zy, 3 * cw, RouletteScene.zeroH, 0, hit == 0 && blink);
    } else {
      _cell(c, gx, zy, 1.5 * cw, RouletteScene.zeroH, 0, hit == 0 && blink);
      _cell(
        c,
        gx + 1.5 * cw,
        zy,
        1.5 * cw,
        RouletteScene.zeroH,
        kDoubleZero,
        hit == kDoubleZero && blink,
      );
    }
    // Números.
    for (var n = 1; n <= 36; n++) {
      final p = s.cellCenter(n);
      _cell(c, p.dx - cw / 2, p.dy - ch / 2, cw, ch, n, hit == n && blink);
    }
    // Exteriores.
    for (final id in const ['falta', 'par', 'rojo', 'negro', 'impar', 'pasa']) {
      final r = s.outsideRect(id);
      final won =
          !s.overlay.visible && (last?.winners.any((b) => b.id == id) ?? false);
      Px.box(
        c,
        r.left,
        r.top,
        r.width,
        r.height,
        fill: won && blink ? Palette.goldDark : Palette.feltDark,
        border: Palette.paper,
      );
      if (id == 'rojo' || id == 'negro') {
        _diamond(
          c,
          r.center.dx,
          r.center.dy,
          id == 'rojo' ? Palette.lantern : Palette.ink,
        );
      } else {
        _num.render(
          c,
          s.table.bets[id]!.label,
          Vector2(r.center.dx, r.center.dy),
          anchor: Anchor.center,
        );
      }
    }
    for (var d = 1; d <= 3; d++) {
      final r = s.outsideRect('docena:$d');
      final won =
          !s.overlay.visible &&
          (last?.winners.any((b) => b.id == 'docena:$d') ?? false);
      Px.box(
        c,
        r.left,
        r.top,
        r.width,
        r.height,
        fill: won && blink ? Palette.goldDark : Palette.feltDark,
        border: Palette.paper,
      );
      _num.render(
        c,
        '${12 * d - 11}-${12 * d}',
        Vector2(r.center.dx, r.center.dy),
        anchor: Anchor.center,
      );
    }
    for (var k = 1; k <= 3; k++) {
      final r = s.outsideRect('columna:$k');
      final won =
          !s.overlay.visible &&
          (last?.winners.any((b) => b.id == 'columna:$k') ?? false);
      Px.box(
        c,
        r.left,
        r.top,
        r.width,
        r.height,
        fill: won && blink ? Palette.goldDark : Palette.feltDark,
        border: Palette.paper,
      );
      _num.render(
        c,
        '2 A 1',
        Vector2(r.center.dx, r.center.dy),
        anchor: Anchor.center,
      );
    }

    // Fichas en el tapete (o, tras girar, las de la última tirada que ganaron).
    for (final MapEntry(key: id, value: amount) in s.table.stakes.entries) {
      final a = s.anchorOf(id);
      drawChip(c, a.dx.roundToDouble(), a.dy.roundToDouble(), 5, amount);
    }

    // Línea de información.
    final iy = top + 362;
    final flash = s.flashLabel;
    if (flash != null) {
      _gold.render(c, flash, Vector2(w / 2, iy), anchor: Anchor.center);
    } else if (last != null && !s.overlay.visible) {
      final n = last.pocket;
      final color = isGreen(n) ? 'VERDE' : (isRed(n) ? 'ROJO' : 'NEGRO');
      final res = last.returned > 0
          ? 'GANAS ${formatChips(last.returned)}'
          : 'SIN PREMIO';
      (last.returned > 0 ? _gold : _grey).render(
        c,
        'SALIÓ ${pocketLabel(n)} $color · $res',
        Vector2(w / 2, iy),
        anchor: Anchor.center,
      );
    } else if (s.table.stakes.isNotEmpty) {
      _grey.render(
        c,
        'APUESTA ${formatChips(s.table.totalStake)}',
        Vector2(w / 2, iy),
        anchor: Anchor.center,
      );
    } else {
      _grey.render(
        c,
        'TOCA EL TAPETE PARA APOSTAR',
        Vector2(w / 2, iy),
        anchor: Anchor.center,
      );
    }
    _dim.render(
      c,
      'RULETA ${s.variant.label} · SIN DINERO REAL',
      Vector2(w / 2, top + 456),
      anchor: Anchor.center,
    );
  }

  void _cell(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    int n,
    bool lit,
  ) {
    final fill = lit
        ? Palette.gold
        : (isGreen(n)
              ? Palette.feltDark
              : (isRed(n) ? Palette.lantern : Palette.ink));
    Px.rect(c, x, y, w, h, Palette.paper);
    Px.rect(c, x + 1, y + 1, w - 1, h - 1, fill);
    (lit ? _ink : _num).render(
      c,
      pocketLabel(n),
      Vector2(x + w / 2, y + h / 2),
      anchor: Anchor.center,
    );
  }

  void _diamond(Canvas c, double cx, double cy, Color color) {
    for (var i = 0; i < 7; i++) {
      final half = i < 4 ? i : 6 - i;
      Px.rect(c, cx - half * 2 - 1, cy - 3 + i, half * 4 + 2, 1, color);
    }
  }
}

/// La rueda girando sobre el tapete; al terminar enseña el número.
class WheelOverlay extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  WheelOverlay(this.s) : super(priority: 20);

  final RouletteScene s;
  bool visible = false;
  RouletteSpin? _spin;
  double _t = 0;
  double _w0 = 0;
  double _ballEnd = 0;
  bool _revealed = false;

  /// La bola ya cayó: se puede enseñar el número.
  bool get revealed => !visible || _revealed;
  final _big = PixelFont.title(color: Palette.paper, size: 32);
  final _text = PixelFont.body(color: Palette.paper);
  final _wheelPaint = Paint()..filterQuality = FilterQuality.none;
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _grey = PixelFont.body(color: Palette.greyLight);

  static const ballTime = 3.4; // la bola cae en la casilla
  static const wheelTime = 4.2; // la rueda casi se para
  static const closeTime = 5.6; // vuelve al tapete

  static const double _wheelTurn = 1.6 * math.pi; // lo que gira la rueda
  static const double _ballTurns = 4.5 * 2 * math.pi;

  @override
  Future<void> onLoad() async {
    size = game.size;
  }

  @override
  bool containsLocalPoint(Vector2 point) => visible;

  void start(RouletteSpin spin) {
    _spin = spin;
    _t = 0;
    _revealed = false;
    _w0 = (s.random ?? math.Random()).nextDouble() * 2 * math.pi;
    final wheel = s.wheel;
    // La bola acaba en la casilla sorteada, girando con la rueda.
    _ballEnd = _wheelAngleQ(ballTime) + wheel.centerOf(spin.pocket);
    visible = true;
  }

  double _ease(double x) => 1 - math.pow(1 - x.clamp(0, 1), 3).toDouble();

  /// Ángulo de la rueda en el instante [t] (sentido horario).
  double _wheelAngle(double t) => _w0 + _wheelTurn * _ease(t / wheelTime);

  /// El mismo ángulo, ajustado al fotograma que se dibuja.
  double _wheelAngleQ(double t) {
    final step = s.wheel.frameStep;
    return (_wheelAngle(t) / step).round() * step;
  }

  @override
  void update(double dt) {
    if (!visible) return;
    _t += dt;
    if (_t >= ballTime && !_revealed) {
      _revealed = true;
      s.reveal();
    }
    if (_t >= closeTime) visible = false;
  }

  @override
  void onTapUp(TapUpEvent event) {
    // Tocar acelera: primero hasta el resultado, luego cierra.
    if (_t < ballTime) {
      _t = ballTime;
      // Saltar el giro corta el rodar de la bola: solo se oye caer.
      s.game.sounds.stop(Sfx.ruletaGiro);
      s.game.sounds.play(Sfx.diceThrow, volume: 0.5);
    } else {
      visible = false;
    }
  }

  @override
  void render(Canvas canvas) {
    final c = canvas;
    if (!visible) return;
    final w = game.size.x;
    final cx = (w / 2).floorToDouble();
    final cy = (s.top + 190).floorToDouble();
    final wheel = s.wheel;
    final spin = _spin!;

    Px.box(
      c,
      cx - 96,
      cy - 100,
      192,
      220,
      fill: Palette.night,
      border: Palette.goldDark,
    );

    final frameAngle = _wheelAngleQ(_t);
    final k = (frameAngle / wheel.frameStep).round() % wheel.frames.length;
    final img = wheel.frames[k];
    final left = cx - wheel.radius;
    final topY = cy - 10 - wheel.radius;
    c.drawImage(img, Offset(left, topY), _wheelPaint);

    // Bola: da vueltas al revés por la pista y cae en su casilla.
    final double angle;
    final double radius;
    if (_t < ballTime) {
      final x = _t / ballTime;
      angle = _ballEnd + _ballTurns * (1 - _ease(x));
      final fall = ((x - 0.7) / 0.3).clamp(0.0, 1.0);
      final bounce = fall > 0 && fall < 1
          ? math.sin(fall * math.pi * 3) * 3 * (1 - fall)
          : 0;
      radius =
          wheel.trackRadius -
          (wheel.trackRadius - wheel.pocketRadius) * fall +
          bounce;
    } else {
      angle = frameAngle + wheel.centerOf(spin.pocket);
      radius = wheel.pocketRadius;
    }
    final bx = (cx + math.sin(angle) * radius).roundToDouble();
    final by = (topY + wheel.radius - math.cos(angle) * radius).roundToDouble();
    Px.rect(c, bx - 1, by - 2, 3, 5, Palette.paper);
    Px.rect(c, bx - 2, by - 1, 5, 3, Palette.paper);
    Px.rect(c, bx - 1, by + 1, 2, 1, Palette.greyLight);

    // Resultado.
    final ry = cy + wheel.radius + 2;
    if (_t >= ballTime) {
      final n = spin.pocket;
      final fill = isGreen(n)
          ? Palette.felt
          : (isRed(n) ? Palette.lantern : Palette.ink);
      Px.box(c, cx - 26, ry, 52, 34, fill: fill, border: Palette.goldLight);
      _big.render(
        c,
        pocketLabel(n),
        Vector2(cx, ry + 17),
        anchor: Anchor.center,
      );
      final txt = spin.returned > 0
          ? 'GANAS ${formatChips(spin.returned)}'
          : 'SIN PREMIO';
      (spin.returned > 0 ? _gold : _grey).render(
        c,
        txt,
        Vector2(cx, ry + 46),
        anchor: Anchor.center,
      );
    } else {
      _text.render(c, 'NO VA MÁS', Vector2(cx, ry + 17), anchor: Anchor.center);
    }
  }
}

/// Panel con las estadísticas de la sesión y la tabla de pagos.
class StatsOverlay extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  StatsOverlay(this.s) : super(priority: 30);

  final RouletteScene s;
  bool visible = false;
  final _title = PixelFont.title(color: Palette.goldLight);
  final _text = PixelFont.body(color: Palette.paper);
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _gold = PixelFont.body(color: Palette.goldLight);

  @override
  Future<void> onLoad() async => size = game.size;

  @override
  bool containsLocalPoint(Vector2 point) => visible;

  @override
  void onTapUp(TapUpEvent event) => visible = false;

  String _pct(int n, int total) =>
      total == 0 ? '-' : '$n (${(100 * n / total).round()} %)';

  @override
  void render(Canvas canvas) {
    final c = canvas;
    if (!visible) return;
    final x = s.x0 + 8;
    final y = s.top + 40;
    Px.box(
      c,
      x,
      y,
      224,
      312,
      fill: Palette.night,
      border: Palette.goldDark,
      highlight: Palette.nightBlue,
    );
    _title.render(
      c,
      'ESTADÍSTICAS',
      Vector2(x + 112, y + 14),
      anchor: Anchor.center,
    );

    final st = RouletteStats(s.table.history);
    final net = s.table.sessionNet;
    final rows = <(String, String)>[
      ('TIRADAS', '${st.spins}'),
      ('ROJO', _pct(st.red, st.spins)),
      ('NEGRO', _pct(st.black, st.spins)),
      ('CERO', _pct(st.zero, st.spins)),
      ('PAR / IMPAR', '${st.even} / ${st.odd}'),
      ('1-18 / 19-36', '${st.low} / ${st.high}'),
      (
        'MÁS REPETIDOS',
        st.hot().isEmpty ? '-' : st.hot().map(pocketLabel).join(', '),
      ),
      ('BALANCE', '${net > 0 ? '+' : ''}${formatChips(net)}'),
    ];
    var ry = y + 34.0;
    for (final (k, v) in rows) {
      _grey.render(c, k, Vector2(x + 10, ry));
      _text.render(c, v, Vector2(x + 214, ry), anchor: Anchor.topRight);
      ry += 13;
    }
    _grey.render(c, 'CADA NÚMERO TIENE LA MISMA', Vector2(x + 10, ry + 2));
    _grey.render(c, 'PROBABILIDAD EN CADA TIRADA.', Vector2(x + 10, ry + 13));

    ry += 34;
    _gold.render(c, 'PAGOS', Vector2(x + 10, ry));
    ry += 14;
    const pays = [
      ('PLENO (1 NÚMERO)', '35 A 1'),
      ('CABALLO (2)', '17 A 1'),
      ('TRANSVERSAL O TRÍO (3)', '11 A 1'),
      ('CUADRO (4)', '8 A 1'),
      ('SEISENA (6)', '5 A 1'),
      ('DOCENA O COLUMNA', '2 A 1'),
      ('ROJO, PAR, 1-18...', '1 A 1'),
    ];
    for (final (k, v) in pays) {
      _grey.render(c, k, Vector2(x + 10, ry));
      _text.render(c, v, Vector2(x + 214, ry), anchor: Anchor.topRight);
      ry += 12;
    }
    final rtp = s.variant == RouletteVariant.european ? '97,3 %' : '94,7 %';
    _gold.render(
      c,
      'RTP $rtp EN TODAS LAS APUESTAS',
      Vector2(x + 112, ry + 8),
      anchor: Anchor.center,
    );
    _grey.render(
      c,
      'TOCA PARA CERRAR',
      Vector2(x + 112, y + 300),
      anchor: Anchor.center,
    );
  }
}
