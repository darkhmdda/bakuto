import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/slots/slot_machine.dart';
import '../../games/slots/video_slot.dart';
import '../bakuto_game.dart';
import '../ui/bet_selector.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';
import '../ui/slot_art.dart';

enum _ReelMode { stopped, spinning, braking }

/// Un rodillo en pantalla. [pos] es la posición en píxeles de la fila de
/// arriba dentro de la tira (cada símbolo ocupa [SlotsScene.cell] px); al
/// girar baja, así los símbolos caen hacia abajo como en una máquina real.
class _Reel {
  _Reel(this.strip);

  final List<SlotSymbol> strip;
  double pos = 0;
  _ReelMode mode = _ReelMode.stopped;

  /// Dónde debe quedar (fila de arriba) y dónde empieza a frenar.
  double target = 0;
  double brakeFrom = 0;
  double brakeT = 0;

  double get length => strip.length * SlotsScene.cell;
}

/// Tragaperras: la clásica de 3 rodillos y 1 línea, o la de 5 rodillos y
/// 5 líneas (se cambia con el botón de arriba).
class SlotsScene extends Component with HasGameReference<BakutoGame> {
  /// [random] solo para pruebas y capturas: en el juego, azar seguro.
  SlotsScene({this.random, bool fiveReels = false}) : _five = fiveReels;

  final math.Random? random;
  late final SlotMachine machine = SlotMachine(game.wallet, random: random);
  late final VideoSlotMachine video = VideoSlotMachine(
    game.wallet,
    random: random,
  );

  static const double cell = 32;
  static const double speed = 1100; // px/s girando
  static const double brake = 128; // px de frenada (4 símbolos)
  static const double brakeTime = 3 * brake / speed; // frenada suave sin saltos

  /// Máquina activa: 5 rodillos o la clásica.
  bool _five;
  bool get fiveReels => _five;
  double get reelW => _five ? 36 : 40;
  double get reelGap => _five ? 3 : 4;
  int get reelCount => _five ? 5 : 3;
  double get windowW => reelCount * reelW + (reelCount - 1) * reelGap;

  List<_Reel> _reels = [];

  SlotSpin? _result;

  /// El resultado ya se ve (los tres rodillos pararon).
  bool _shown = true;
  double _spinTime = 0;

  /// Momento (en [_spinTime]) en que se pulsó PARAR, o `null`.
  double? _hurryAt;

  /// Tiempo desde que se vio el último resultado: evita que un toque tardío
  /// en PARAR lance otra tirada sin querer.
  double _sinceReveal = 1;
  double _flash = 0;

  late double _top;
  late double _cx;
  late double _x0;
  late BetSelector _bet;
  late final PixelButton _spin;
  late final PixelButton _switch;
  late final ChipCounter _counter;

  double get winX => (_cx - windowW / 2).floorToDouble();
  double reelX(int i) => winX + i * (reelW + reelGap);
  double get winY => _top + 92;

  @override
  Future<void> onLoad() async {
    _top = game.safeTop;
    _cx = (game.size.x / 2).floorToDouble();
    _x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();

    add(_Cabinet(this));
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(52, 16),
        position: Vector2(_x0 + 4, _top + 6),
        color: Palette.wood,
        onPressed: () {
          if (_shown) game.goBack();
        },
      ),
    );
    _switch = PixelButton(
      label: '',
      size: Vector2(76, 16),
      position: Vector2(_x0 + 60, _top + 6),
      color: Palette.wood,
      onPressed: () {
        if (_shown) _setMachine(five: !_five);
      },
    );
    _counter = ChipCounter(position: Vector2(_x0 + 140, _top + 6));
    addAll([_switch, _counter]);
    _setMachine(five: _five);

    _spin = PixelButton(
      label: 'GIRAR',
      size: Vector2(232, 24),
      position: Vector2(_x0 + 4, _top + 413),
      sound: null,
      onPressed: spin,
    );
    add(_spin);
  }

  /// Monta la máquina elegida: sus rodillos y su selector de apuesta.
  void _setMachine({required bool five}) {
    if (isLoaded) remove(_bet);
    _five = five;
    _result = null;
    // Cada rodillo enseña al entrar una posición cualquiera de su tira.
    final rnd = math.Random();
    final strips = five ? VideoSlotMachine.strips : SlotMachine.strips;
    _reels = [
      for (final s in strips) _Reel(s)..pos = rnd.nextInt(s.length) * cell,
    ];
    _bet = BetSelector(
      steps: five
          ? [for (final b in VideoSlotMachine.lineBets) b * 5]
          : SlotMachine.bets,
      position: Vector2(_x0 + 4, _top + 386),
    );
    add(_bet);
    _switch.label = five ? '3 RODILLOS' : '5 RODILLOS';
  }

  /// Los rodillos están girando (aún no se ve el resultado).
  bool get spinning => !_shown;

  /// Botón GIRAR: tira, o si ya giran, los hace parar antes.
  void spin() {
    if (!_shown) {
      _hurryAt ??= _spinTime;
      return;
    }
    if (_sinceReveal < 0.35) return;
    final SlotSpin? result = _five
        ? video.spin(_bet.value ~/ VideoSlotMachine.lines.length)
        : machine.spin(_bet.value);
    if (result == null) return;
    game.sounds.play(Sfx.palanca, volume: 0.8);
    game.sounds.loop(Sfx.rodillos, volume: 0.5);
    _humming = true;
    _result = result;
    _shown = false;
    _hurryAt = null;
    _spinTime = 0;
    // El premio ya está en el monedero, pero no se enseña hasta que paren.
    _counter.hidden = result.win;
    for (final r in _reels) {
      r.mode = _ReelMode.spinning;
    }
  }

  @override
  void update(double dt) {
    _flash += dt;
    _sinceReveal += dt;
    if (!_shown) {
      // Al volver a la mesa con los rodillos girando, vuelve el zumbido.
      if (!_humming) {
        game.sounds.loop(Sfx.rodillos, volume: 0.5);
        _humming = true;
      }
      _spinTime += dt;
      for (var i = 0; i < _reels.length; i++) {
        _updateReel(i, dt);
      }
      if (_reels.every((r) => r.mode == _ReelMode.stopped)) _reveal();
    }
    _bet.enabled = _shown;
    _switch.enabled = _shown;
    _spin.label = _shown ? 'GIRAR' : 'PARAR';
    _spin.enabled = _shown ? _bet.value > 0 : _hurryAt == null;
  }

  void _updateReel(int i, double dt) {
    final r = _reels[i];
    switch (r.mode) {
      case _ReelMode.stopped:
        return;
      case _ReelMode.spinning:
        r.pos -= speed * dt;
        // Cada rodillo para a su hora (antes si se pulsó PARAR), y nunca
        // antes de que el anterior haya empezado a frenar.
        final hurry = _hurryAt;
        var due = 0.6 + 0.35 * i;
        if (hurry != null) due = math.min(due, hurry + 0.12 * i);
        final prevBraking =
            i == 0 ||
            _reels[i - 1].mode == _ReelMode.braking ||
            _reels[i - 1].mode == _ReelMode.stopped;
        if (_spinTime >= due && prevBraking) {
          // El rodillo va tan rápido que se ve borroso: se coloca ya a
          // [brake] px de su posición sorteada y frena desde ahí, así para
          // siempre a tiempo (antes seguía girando hasta casi un segundo).
          final stop = _result!.stops[i];
          final goal = ((stop - 1) % r.strip.length) * cell;
          final from = goal + brake + (r.pos / r.length).floor() * r.length;
          r
            ..brakeFrom = from
            ..pos = from
            ..target = from - brake
            ..brakeT = 0
            ..mode = _ReelMode.braking;
        }
      case _ReelMode.braking:
        r.brakeT += dt;
        final f = math.min(1.0, r.brakeT / brakeTime);
        final eased = 1 - math.pow(1 - f, 3);
        r.pos = r.brakeFrom - brake * eased;
        if (f >= 1) {
          r
            ..pos = r.target % r.length
            ..mode = _ReelMode.stopped;
          game.sounds.play(Sfx.rodilloPara, volume: 0.8);
        }
    }
  }

  void _reveal() {
    _shown = true;
    _sinceReveal = 0;
    _counter.hidden = 0;
    _flash = 0;
    game.sounds.stop(Sfx.rodillos);
    _humming = false;
    final r = _result;
    if (r != null) {
      // Toda línea ganadora suena; los premios que superan la apuesta
      // traen además la fanfarria y la lluvia de fichas.
      if (r.win > 0) game.sounds.play(Sfx.tragaperrasPremio, volume: 0.8);
      game.celebrate(r.win, r.bet);
      game.recordRound(RoundEvent(GameId.slots, wagered: r.bet, payout: r.win));
    }
  }

  /// El bucle de los rodillos está sonando.
  bool _humming = false;

  @override
  void onRemove() {
    _humming = false;
    super.onRemove();
  }

  /// Símbolo de la fila [row] (0 arriba) del rodillo [i] y su desplazamiento.
  (SlotSymbol, double) symbolAt(int i, int row) {
    final r = _reels[i];
    final p = r.pos % r.length;
    final first = (p / cell).floor();
    final off = (p - first * cell).roundToDouble();
    return (r.strip[(first + row) % r.strip.length], row * cell - off);
  }
}

/// Mueble de la máquina: cartel, rodillos, línea de pago, premio y tabla.
class _Cabinet extends Component with HasGameReference<BakutoGame> {
  _Cabinet(this.s) : super(priority: -10);

  final SlotsScene s;

  final _sign = PixelFont.title(color: Palette.neonPink);
  final _signDim = PixelFont.title(color: Palette.lanternDark);
  final _sub = PixelFont.body(color: Palette.neonCyan);
  final _row = PixelFont.body(color: Palette.paper);
  final _rowDim = PixelFont.body(color: Palette.greyLight);
  final _rowHit = PixelFont.body(color: Palette.ink);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _grey = PixelFont.body(color: Palette.grey);

  @override
  void render(Canvas c) {
    final w = game.size.x;
    final top = s._top;
    final cx = s._cx;

    // Fondo: pared de madera oscura con listones.
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);
    for (var y = 0.0; y < game.size.y; y += 16) {
      Px.rect(c, 0, y, w, 1, Palette.night);
    }

    // Mueble.
    final bx = cx - 108;
    final by = top + 28;
    Px.box(c, bx, by, 216, 346, fill: Palette.lanternDark);
    Px.rect(c, bx + 3, by + 3, 210, 340, Palette.lantern);
    Px.rect(c, bx + 3, by + 3, 210, 1, Palette.lanternGlow);

    // Cartel de neón con parpadeo ocasional.
    final t = s._flash;
    final flicker = math.sin(t * 11) > 0.98;
    Px.box(c, cx - 70, by + 8, 140, 44, fill: Palette.ink);
    Px.rect(c, cx - 67, by + 11, 134, 1, Palette.neonPink);
    Px.rect(c, cx - 67, by + 48, 134, 1, Palette.neonPink);
    (flicker ? _signDim : _sign).render(
      c,
      '大当り',
      Vector2(cx, by + 24),
      anchor: Anchor.center,
    );
    _sub.render(
      c,
      s.fiveReels ? '5 RODILLOS · 5 LÍNEAS' : 'TRAGAPERRAS',
      Vector2(cx, by + 40),
      anchor: Anchor.center,
    );

    // Ventana de los rodillos.
    final x0 = s.winX;
    final y0 = s.winY;
    final winW = s.windowW;
    const winH = 3 * SlotsScene.cell;
    final reelW = s.reelW;
    Px.box(
      c,
      x0 - 4,
      y0 - 4,
      winW + 8,
      winH + 8,
      fill: Palette.goldDark,
      highlight: Palette.gold,
    );
    final symX = ((reelW - SlotArt.size) / 2).floorToDouble();
    for (var i = 0; i < s.reelCount; i++) {
      final rx = s.reelX(i);
      Px.rect(c, rx, y0, reelW, winH, Palette.dusk);
      c.save();
      c.clipRect(Rect.fromLTWH(rx, y0, reelW, winH));
      for (var row = 0; row < 4; row++) {
        final (sym, dy) = s.symbolAt(i, row);
        SlotArt.draw(c, sym, rx + symX, y0 + dy + 4);
      }
      c.restore();
      // Sombra arriba y abajo: da sensación de cilindro.
      Px.rect(c, rx, y0, reelW, 2, Palette.nightBlue);
      Px.rect(c, rx, y0 + winH - 2, reelW, 2, Palette.nightBlue);
    }

    // Líneas de pago: marcas a los lados y, si hay premio, la línea que paga
    // parpadeando.
    final result = s._result;
    final won = s._shown && (result?.win ?? 0) > 0;
    final blinkOn = (t * 4).floor().isEven;
    final rows = s.fiveReels ? const [0, 1, 2] : const [1];
    for (final row in rows) {
      final ly = y0 + row * SlotsScene.cell + SlotsScene.cell / 2;
      Px.rect(c, x0 - 10, ly, 6, 1, Palette.gold);
      Px.rect(c, x0 + winW + 4, ly, 6, 1, Palette.gold);
      Px.rect(c, x0 - 9, ly - 1, 3, 3, Palette.gold);
      Px.rect(c, x0 + winW + 6, ly - 1, 3, 3, Palette.gold);
    }
    if (won && blinkOn) {
      if (result is VideoSpinResult) {
        for (final w in result.wins) {
          _drawLine(c, VideoSlotMachine.lines[w.line], w.count);
        }
      } else {
        _drawLine(c, const [1, 1, 1], 3);
      }
    }

    // Marcador del premio.
    final py = y0 + winH + 10;
    Px.box(c, cx - 90, py, 180, 16, fill: Palette.ink);
    final String text;
    if (!s._shown) {
      text = 'SUERTE...';
    } else if (result == null) {
      text = s.fiveReels
          ? '5 LÍNEAS · DESDE LA IZQUIERDA'
          : 'PAGA LA LÍNEA CENTRAL';
    } else if (result is VideoSpinResult && result.wins.length > 1) {
      text = 'PREMIO ${formatChips(result.win)} · ${result.wins.length} LÍNEAS';
    } else if (result.win > 0) {
      text = 'PREMIO ${formatChips(result.win)}';
    } else {
      text = 'SIN PREMIO';
    }
    (won ? _gold : _rowDim).render(
      c,
      text,
      Vector2(cx, py + 8),
      anchor: Anchor.center,
    );

    // Tabla de pagos: se iluminan las filas que han pagado.
    final ty = py + 24;
    Px.box(c, cx - 100, ty, 200, 104, fill: Palette.ink);
    if (s.fiveReels) {
      _videoPaytable(c, cx, ty, won ? result as VideoSpinResult : null);
    } else {
      _classicPaytable(c, cx, ty, won ? (result as SpinResult).pay : null);
    }

    // Bandeja de monedas: se llena cuando hay premio.
    final trayY = top + 344;
    Px.box(
      c,
      cx - 60,
      trayY,
      120,
      18,
      fill: Palette.ink,
      highlight: Palette.dusk,
    );
    Px.rect(c, cx - 56, trayY + 12, 112, 2, Palette.goldDark);
    if (won) {
      final n = math.min(9, 2 + (result!.win / _betOf(result) / 10).ceil());
      for (var i = 0; i < n; i++) {
        Px.coin(
          c,
          cx - 4 - (n - 1) * 5 + i * 10,
          trayY + 6 - (i.isOdd ? 2 : 0),
        );
      }
    }

    _grey.render(
      c,
      s.fiveReels
          ? 'RTP 94,7 % · SIN DINERO REAL'
          : 'RTP 94,9 % · SIN DINERO REAL',
      Vector2(cx, top + 452),
      anchor: Anchor.center,
    );
  }

  static int _betOf(SlotSpin r) => switch (r) {
    VideoSpinResult v => v.bet,
    SpinResult x => x.bet,
    _ => 1,
  };

  /// Dibuja una línea de pago por el centro de las celdas de [rows], hasta el
  /// rodillo [count]; entre rodillos baja o sube en vertical (nada en
  /// diagonal: así se queda a píxel entero).
  void _drawLine(Canvas c, List<int> rows, int count) {
    const color = Palette.goldLight;
    double yOf(int row) => s.winY + row * SlotsScene.cell + SlotsScene.cell / 2;
    for (var i = 0; i < count; i++) {
      final x = s.reelX(i);
      final y = yOf(rows[i]);
      Px.rect(c, x, y - SlotsScene.cell / 2, s.reelW, 1, color);
      Px.rect(c, x, y + SlotsScene.cell / 2 - 1, s.reelW, 1, color);
      Px.rect(c, x, y - SlotsScene.cell / 2, 1, SlotsScene.cell, color);
      Px.rect(
        c,
        x + s.reelW - 1,
        y - SlotsScene.cell / 2,
        1,
        SlotsScene.cell,
        color,
      );
    }
  }

  void _classicPaytable(Canvas c, double cx, double ty, SlotPay? hit) {
    _grey.render(
      c,
      'PAGOS (× APUESTA)',
      Vector2(cx, ty + 7),
      anchor: Anchor.center,
    );
    for (var i = 0; i < SlotMachine.paytable.length; i++) {
      final p = SlotMachine.paytable[i];
      final y = ty + 16 + i * 11;
      final isHit = identical(p, hit);
      if (isHit) Px.rect(c, cx - 97, y - 1, 194, 10, Palette.gold);
      final paint = isHit ? _rowHit : (i < 6 ? _row : _rowDim);
      paint.render(
        c,
        p.label,
        Vector2(cx - 92, y + 4),
        anchor: Anchor.centerLeft,
      );
      paint.render(
        c,
        '×${p.multiplier}',
        Vector2(cx + 92, y + 4),
        anchor: Anchor.centerRight,
      );
    }
  }

  void _videoPaytable(Canvas c, double cx, double ty, VideoSpinResult? r) {
    _grey.render(
      c,
      'PAGOS (× APUESTA POR LÍNEA)',
      Vector2(cx, ty + 7),
      anchor: Anchor.center,
    );
    const cols = [40.0, 64.0, 92.0];
    for (var k = 0; k < 3; k++) {
      _rowDim.render(
        c,
        '${k + 3}',
        Vector2(cx + cols[k], ty + 20),
        anchor: Anchor.centerRight,
      );
    }
    var i = 0;
    for (final MapEntry(key: sym, value: pays)
        in VideoSlotMachine.paytable.entries) {
      final y = ty + 28 + i * 12;
      final isHit = r?.wins.any((w) => w.symbol == sym) ?? false;
      if (isHit) Px.rect(c, cx - 97, y - 1, 194, 10, Palette.gold);
      final paint = isHit ? _rowHit : _row;
      paint.render(
        c,
        sym == SlotSymbol.haku ? 'SELLO DORADO' : sym.label,
        Vector2(cx - 92, y + 4),
        anchor: Anchor.centerLeft,
      );
      for (var k = 0; k < 3; k++) {
        paint.render(
          c,
          '${pays[k]}',
          Vector2(cx + cols[k], y + 4),
          anchor: Anchor.centerRight,
        );
      }
      i++;
    }
  }
}
