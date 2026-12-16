import 'dart:math' as math;
import 'dart:ui';

import 'package:card_table_engine/card_table_engine.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/services.dart';

import '../../core/pixel.dart';
import '../../core/sound.dart';
import '../bakuto_game.dart';
import 'card_art.dart';
import 'pixel_draw.dart';

/// Qué ilustración lleva cada puesto del vestíbulo.
enum TileArt {
  blackjack,
  slots,
  roulette,
  videoPoker,
  scratch,
  keno,
  holdem,
  baccarat,
  chohan,
}

/// Un puesto del vestíbulo: cortina noren arriba, una escena pixel animada
/// del juego y el nombre en una tablilla. Al tocarlo se hunde un píxel, la
/// cortina se mueve y se entra en la mesa.
class GameTile extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  GameTile({
    required this.lines,
    required this.art,
    required this.curtain,
    required this.onPressed,
    super.position,
    double phase = 0,
  }) : _t = phase,
       super(size: Vector2(w, h));

  static const double w = 72;
  static const double h = 98;

  /// El nombre en una o dos líneas.
  final List<String> lines;
  final TileArt art;
  final Color curtain;
  final VoidCallback onPressed;

  double _t;
  bool _pressed = false;

  /// Tiempo desde el último toque: mueve la cortina.
  double _flap = 10;

  final _label = PixelFont.body(color: Palette.paper);

  @override
  void update(double dt) {
    _t += dt;
    _flap += dt;
  }

  @override
  void onTapDown(TapDownEvent event) {
    _pressed = true;
    _flap = 0;
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!_pressed) return;
    _pressed = false;
    if (game.settings.vibration) HapticFeedback.selectionClick();
    game.sounds.play(Sfx.puerta, volume: 0.6);
    onPressed();
  }

  @override
  void onTapCancel(TapCancelEvent event) => _pressed = false;

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final dy = _pressed ? 1.0 : 0.0;
    // Sombra y marco de madera.
    if (!_pressed) Px.rect(c, 1, h - 1, w - 1, 1, Palette.ink);
    Px.box(
      c,
      0,
      dy,
      w,
      h - 1,
      fill: Palette.wood,
      highlight: Palette.woodLight,
    );
    // Ventana con la escena.
    const ax = 4.0, ay = 16.0;
    Px.rect(c, ax - 1, ay - 1 + dy, 66, 58, Palette.ink);
    c.save();
    c.clipRect(Rect.fromLTWH(ax, ay + dy, 64, 56));
    TileArtPainter.paint(c, art, ax, ay + dy, _t);
    c.restore();
    _noren(c, dy);
    // Tablilla con el nombre.
    final ly = 76 + dy;
    Px.rect(c, 3, ly, w - 6, 18, Palette.woodDark);
    if (lines.length == 1) {
      _label.render(
        c,
        lines.first,
        Vector2(w / 2, ly + 9),
        anchor: Anchor.center,
      );
    } else {
      for (var i = 0; i < 2; i++) {
        _label.render(
          c,
          lines[i],
          Vector2(w / 2, ly + 5 + i * 8),
          anchor: Anchor.center,
        );
      }
    }
  }

  /// Cortina noren de tres paños; tras un toque se balancea un momento.
  void _noren(Canvas c, double dy) {
    final swing = _flap < 0.6
        ? (math.sin(_flap * 18) * 3 * (1 - _flap / 0.6)).round()
        : 0;
    Px.rect(c, 2, 2 + dy, w - 4, 2, Palette.woodDark); // barra
    const pw = 22.0;
    for (var i = 0; i < 3; i++) {
      final x = 3 + i * (pw + 1);
      final len = 13 + (i == 1 ? 0 : 1);
      final off = i == 1 ? -swing : swing;
      Px.rect(c, x, 4 + dy, pw, 4, curtain);
      // El bajo del paño se mueve (cortado en dos tramos).
      Px.rect(c, x + off.clamp(-2, 2), 8 + dy, pw, len - 4, curtain);
      Px.rect(c, x + off.clamp(-2, 2), 4 + len + dy, pw, 1, Palette.ink);
    }
    // Emblema en el paño del centro: un rombo claro.
    final cx = w / 2 - swing.clamp(-2, 2);
    Px.rect(c, cx - 1, 7 + dy, 2, 1, Palette.paper);
    Px.rect(c, cx - 2, 8 + dy, 4, 2, Palette.paper);
    Px.rect(c, cx - 1, 10 + dy, 2, 1, Palette.paper);
  }
}

/// Las nueve escenas de los puestos (64×56), dibujadas por código.
abstract final class TileArtPainter {
  static final _ink = PixelFont.body(color: Palette.ink);
  static final _red = PixelFont.body(color: Palette.lantern);
  static final _gold = PixelFont.body(color: Palette.goldLight);
  static final _cyan = PixelFont.body(color: Palette.neonCyan);
  static final _grey = PixelFont.body(color: Palette.greyLight);

  /// Partes fijas de las escenas, grabadas una vez: el vestíbulo dibuja
  /// nueve escenas a la vez y así gasta mucho menos en cada fotograma.
  static final Map<String, Picture> _pictures = {};

  static void _still(
    Canvas c,
    String key,
    double x,
    double y,
    void Function(Canvas c, double x, double y) draw,
  ) {
    final pic = _pictures.putIfAbsent(key, () {
      final rec = PictureRecorder();
      draw(Canvas(rec), 0, 0);
      return rec.endRecording();
    });
    c.save();
    c.translate(x, y);
    c.drawPicture(pic);
    c.restore();
  }

  static void paint(Canvas c, TileArt art, double x, double y, double t) {
    switch (art) {
      case TileArt.blackjack:
        _blackjack(c, x, y, t);
      case TileArt.slots:
        _slots(c, x, y, t);
      case TileArt.roulette:
        _roulette(c, x, y, t);
      case TileArt.videoPoker:
        _videoPoker(c, x, y, t);
      case TileArt.scratch:
        _scratch(c, x, y, t);
      case TileArt.keno:
        _keno(c, x, y, t);
      case TileArt.holdem:
        _holdem(c, x, y, t);
      case TileArt.baccarat:
        _baccarat(c, x, y, t);
      case TileArt.chohan:
        _chohan(c, x, y, t);
    }
  }

  static final _ace = PlayingCard(suit: Suit.spades, value: 'A');
  static final _king = PlayingCard(suit: Suit.hearts, value: 'K');

  /// Fieltro con la media luna de la mesa; la segunda carta se da la vuelta.
  static void _blackjack(Canvas c, double x, double y, double t) {
    _still(c, 'blackjack', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.felt);
      for (var i = 0; i < 64; i += 2) {
        final arc = (6 + math.pow((i - 31.5) / 32, 2) * 10).round();
        Px.rect(c, x + i, y + arc, 2, 1, Palette.gold);
      }
    });
    CardArt.draw(c, _ace, x + 8, y + 18, faceUp: true);
    final k = t % 4;
    // Volteo: 0-0,4 s de dorso a cara; 3,6-4 s vuelta al dorso.
    var width = CardArt.w;
    var face = true;
    if (k < 0.4) {
      width = CardArt.w * (k - 0.2).abs() / 0.2;
      face = k >= 0.2;
    } else if (k > 3.6) {
      width = CardArt.w * (k - 3.8).abs() / 0.2;
      face = k < 3.8;
    }
    CardArt.draw(c, _king, x + 30, y + 14, faceUp: face, width: width);
    // Fichas apiladas que crecen de una en una.
    final n = 1 + (t * 1.5).floor() % 4;
    for (var i = 0; i < n; i++) {
      Px.coin(c, x + 55, y + 46 - i * 3);
    }
  }

  /// Máquina roja con tres rodillos que giran y paran uno tras otro.
  static void _slots(Canvas c, double x, double y, double t) {
    _still(c, 'slots', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.nightBlue);
      Px.box(
        c,
        x + 6,
        y + 6,
        48,
        46,
        fill: Palette.lantern,
        highlight: Palette.lanternGlow,
      );
      Px.rect(c, x + 10, y + 9, 40, 3, Palette.goldDark);
      Px.rect(c, x + 14, y + 40, 32, 8, Palette.lanternDark);
      Px.rect(c, x + 22, y + 43, 16, 2, Palette.ink); // ranura
    });
    // Luces del copete que se encienden por turnos.
    for (var i = 0; i < 5; i++) {
      final on = ((t * 6).floor() + i) % 2 == 0;
      Px.rect(
        c,
        x + 12 + i * 8,
        y + 10,
        2,
        1,
        on ? Palette.goldLight : Palette.gold,
      );
    }
    final k = t % 3.2;
    for (var r = 0; r < 3; r++) {
      final rx = x + 11 + r * 13;
      final ry = y + 16;
      Px.box(c, rx, ry, 12, 20, fill: Palette.paper);
      final stopAt = 0.9 + r * 0.35;
      final spinning = k < stopAt;
      // Símbolo que se ve: girando cambia cada fotograma; parado, el 7.
      final pos = spinning ? (t * 22 + r * 3).floor() : 0;
      final offset = spinning ? ((t * 220) % 10).floor() : 5;
      _mini(c, pos + r, rx + 3, ry - 4 + offset);
      _mini(c, pos + r + 1, rx + 3, ry + 6 + offset);
    }
    // Brazo: baja al tirar.
    final pull = k < 0.25 ? 8 : 0;
    Px.rect(c, x + 55, y + 18 + pull, 2, 18 - pull, Palette.greyLight);
    Px.disc(c, x + 56, y + 16 + pull, 2, Palette.lanternGlow);
  }

  /// Símbolo diminuto de los rodillos (6×6).
  static void _mini(Canvas c, int i, double x, double y) {
    switch (i % 4) {
      case 0: // siete
        Px.rect(c, x, y, 6, 1, Palette.lantern);
        Px.rect(c, x + 4, y + 1, 2, 2, Palette.lantern);
        Px.rect(c, x + 3, y + 3, 2, 1, Palette.lantern);
        Px.rect(c, x + 2, y + 4, 2, 2, Palette.lantern);
      case 1: // cereza
        Px.rect(c, x + 3, y, 2, 2, Palette.felt);
        Px.rect(c, x, y + 2, 3, 3, Palette.lantern);
        Px.rect(c, x + 3, y + 3, 3, 3, Palette.lantern);
      case 2: // campana
        Px.rect(c, x + 2, y, 2, 1, Palette.goldDark);
        Px.rect(c, x + 1, y + 1, 4, 3, Palette.gold);
        Px.rect(c, x, y + 4, 6, 1, Palette.gold);
        Px.rect(c, x + 2, y + 5, 2, 1, Palette.goldDark);
      default: // diamante
        Px.rect(c, x + 2, y, 2, 1, Palette.neonCyan);
        Px.rect(c, x + 1, y + 1, 4, 1, Palette.neonCyan);
        Px.rect(c, x, y + 2, 6, 1, Palette.neonCyan);
        Px.rect(c, x + 1, y + 3, 4, 1, Palette.neonCyan);
        Px.rect(c, x + 2, y + 4, 2, 1, Palette.neonCyan);
    }
  }

  /// Rueda que gira despacio y una bola que corre al revés por la pista.
  static void _roulette(Canvas c, double x, double y, double t) {
    _still(c, 'roulette', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.feltDark);
      final cx = x + 32, cy = y + 28;
      Px.disc(c, cx, cy, 25, Palette.ink);
      Px.disc(c, cx, cy, 24, Palette.woodLight);
      Px.disc(c, cx, cy, 21, Palette.wood);
      Px.disc(c, cx, cy, 12, Palette.goldDark);
      Px.disc(c, cx, cy, 10, Palette.gold);
    });
    final cx = x + 32, cy = y + 28;
    // Casillas: 18 cuadritos rojos y negros (y un cero verde).
    const n = 18;
    final turn = t * 0.6;
    for (var i = 0; i < n; i++) {
      final a = turn + i * 2 * math.pi / n;
      final col = i == 0
          ? Palette.felt
          : (i.isOdd ? Palette.lantern : Palette.ink);
      Px.rect(
        c,
        (cx + math.cos(a) * 17 - 1.5).round(),
        (cy + math.sin(a) * 17 - 1.5).round(),
        3,
        3,
        col,
      );
    }
    // Cruceta del centro, que gira con la rueda.
    for (var i = 0; i < 4; i++) {
      final a = turn + i * math.pi / 2;
      Px.rect(
        c,
        (cx + math.cos(a) * 6 - 1).round(),
        (cy + math.sin(a) * 6 - 1).round(),
        2,
        2,
        Palette.goldLight,
      );
    }
    Px.rect(c, cx - 1, cy - 1, 3, 3, Palette.goldLight);
    final b = -t * 2.6;
    Px.rect(
      c,
      (cx + math.cos(b) * 22 - 1).round(),
      (cy + math.sin(b) * 22 - 1).round(),
      2,
      2,
      Palette.paper,
    );
  }

  /// Pantalla de neón con cinco cartas; las dos primeras, GUARDADAS.
  static void _videoPoker(Canvas c, double x, double y, double t) {
    _still(c, 'videopoker', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.night);
      Px.rect(c, x + 2, y + 2, 60, 52, Palette.neonCyan);
      Px.rect(c, x + 3, y + 3, 58, 50, Palette.nightBlue);
    });
    final k = t % 3;
    const ranks = ['A', 'A', 'K', '7', '4'];
    for (var i = 0; i < 5; i++) {
      final cx = x + 5 + i * 11.0;
      // Las tres de la derecha se cambian: un momento de dorso.
      final back = i >= 2 && k > 2.2 && k < 2.2 + 0.1 * (i - 1);
      if (back) {
        Px.box(c, cx, y + 14, 10, 15, fill: Palette.lantern);
        continue;
      }
      Px.box(c, cx, y + 14, 10, 15, fill: Palette.paper);
      final red = i.isOdd;
      (red ? _red : _ink).render(
        c,
        ranks[i],
        Vector2(cx + 5, y + 19),
        anchor: Anchor.center,
      );
      Px.rect(c, cx + 4, y + 24, 2, 2, red ? Palette.lantern : Palette.ink);
    }
    // GUARDADA parpadea bajo las dos primeras.
    if ((t * 2).floor().isEven) {
      Px.rect(c, x + 5, y + 31, 21, 5, Palette.gold);
    }
    _cyan.render(c, 'PAR', Vector2(x + 32, y + 44), anchor: Anchor.center);
  }

  /// Boleto dorado; una moneda rasca las casillas de una en una.
  static void _scratch(Canvas c, double x, double y, double t) {
    _still(c, 'scratch', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.dusk);
      Px.box(
        c,
        x + 6,
        y + 5,
        52,
        46,
        fill: Palette.gold,
        highlight: Palette.goldLight,
      );
    });
    final k = t % 6;
    final done = (k / 0.6).floor(); // casillas descubiertas
    for (var i = 0; i < 9; i++) {
      final cx = x + 10 + (i % 3) * 15.0;
      final cy = y + 9 + (i ~/ 3) * 13.0;
      if (i < done) {
        Px.rect(c, cx, cy, 14, 12, Palette.paper);
        if (i.isEven) {
          Px.coin(c, cx + 3, cy + 2);
        } else {
          Px.rect(c, cx + 5, cy + 4, 4, 4, Palette.lantern);
        }
      } else {
        Px.rect(c, cx, cy, 14, 12, Palette.greyLight);
        Px.rect(c, cx + 1, cy + 1, 12, 1, Palette.paper);
        if (i == done) {
          // La casilla que se está rascando, a medias.
          final part = ((k % 0.6) / 0.6 * 12).floor();
          Px.rect(c, cx + 1, cy + 3, part, 6, Palette.paper);
          final wob = (math.sin(t * 30) * 2).round();
          Px.coin(c, cx + part - 2, cy + 3 + wob);
        }
      }
    }
  }

  /// Cartón de números; salen bolas y se encienden casillas.
  static void _keno(Canvas c, double x, double y, double t) {
    Px.rect(c, x, y, 64, 56, Palette.nightBlue);
    final k = t % 5;
    final lit = (k / 0.25).floor();
    for (var i = 0; i < 40; i++) {
      final cx = x + 4 + (i % 8) * 7.0;
      final cy = y + 20 + (i ~/ 8) * 7.0;
      // Orden de salida fijo pero salteado.
      final order = (i * 17) % 40;
      final on = order < lit;
      Px.rect(c, cx, cy, 6, 6, on ? Palette.lantern : Palette.paper);
      Px.rect(c, cx + 2, cy + 2, 2, 2, on ? Palette.goldLight : Palette.grey);
    }
    // La bola que sale: baja botando por arriba.
    final f = (k % 0.25) / 0.25;
    final bx = x + 8 + ((lit * 13) % 48);
    final by = y + 4 + (f < 0.5 ? f * 16 : (1 - f) * 16).round();
    Px.disc(c, bx, by + 4, 4, Palette.ink);
    Px.disc(c, bx, by + 4, 3, Palette.goldLight);
    Px.rect(c, bx - 1, by + 2, 1, 1, Palette.paper);
  }

  /// Mesa ovalada con las cartas comunitarias saliendo y el bote.
  static void _holdem(Canvas c, double x, double y, double t) {
    _still(c, 'holdem', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.night);
      // Óvalo: filas de ancho variable.
      for (var r = 0; r < 44; r++) {
        final dy = (r - 21.5) / 22;
        final half = (30 * math.sqrt(1 - dy * dy)).round();
        Px.rect(c, x + 32 - half, y + 6 + r, half * 2, 1, Palette.woodLight);
        final inner = math.max(0, half - 3);
        if (r > 2 && r < 41) {
          Px.rect(c, x + 32 - inner, y + 6 + r, inner * 2, 1, Palette.felt);
        }
      }
    });
    final k = t % 5;
    final shown = (k / 0.5).floor().clamp(0, 5);
    for (var i = 0; i < 5; i++) {
      final cx = x + 9 + i * 10.0;
      if (i < shown) {
        Px.box(c, cx, y + 16, 9, 12, fill: Palette.paper);
        Px.rect(
          c,
          cx + 3,
          y + 20,
          3,
          3,
          i.isEven ? Palette.lantern : Palette.ink,
        );
      } else {
        Px.box(c, cx, y + 16, 9, 12, fill: Palette.lanternDark);
      }
    }
    // Bote: fichas que suben y bajan un poco.
    final bob = ((t * 3).floor() % 2).toDouble();
    Px.coin(c, x + 22, y + 34 - bob);
    Px.coin(c, x + 29, y + 35);
    Px.coin(c, x + 36, y + 34 - (1 - bob));
  }

  /// BANCA y JUGADOR; gana un nueve que brilla.
  static void _baccarat(Canvas c, double x, double y, double t) {
    _still(c, 'baccarat', x, y, (c, x, y) {
      Px.rect(c, x, y, 64, 56, Palette.feltDark);
      Px.rect(c, x + 31, y + 4, 2, 48, Palette.gold);
    });
    final k = t % 4;
    for (var side = 0; side < 2; side++) {
      final sx = x + 4 + side * 32.0;
      for (var i = 0; i < 2; i++) {
        final dealt = k > 0.3 + (i * 2 + side) * 0.3;
        final cx = sx + i * 12.0;
        if (!dealt) continue;
        Px.box(c, cx, y + 10, 11, 16, fill: Palette.paper);
        final v = side == 0 ? ['4', '5'][i] : ['K', '6'][i];
        (i == 1 ? _red : _ink).render(
          c,
          v,
          Vector2(cx + 6, y + 18),
          anchor: Anchor.center,
        );
      }
    }
    if (k > 1.8) {
      final flash = (t * 4).floor().isEven;
      Px.box(
        c,
        x + 8,
        y + 32,
        16,
        16,
        fill: flash ? Palette.goldDark : Palette.lanternDark,
      );
      _gold.render(c, '9', Vector2(x + 16, y + 40), anchor: Anchor.center);
      Px.box(c, x + 40, y + 32, 16, 16, fill: Palette.dusk);
      _grey.render(c, '6', Vector2(x + 48, y + 40), anchor: Anchor.center);
    }
  }

  /// Cubilete que se agita, se levanta y enseña dos dados.
  static void _chohan(Canvas c, double x, double y, double t) {
    _still(c, 'chohan', x, y, (c, x, y) {
      // Tatami claro con sus juntas.
      Px.rect(c, x, y, 64, 56, Palette.woodLight);
      for (var i = 0; i < 64; i += 4) {
        Px.rect(c, x + i, y, 1, 56, Palette.wood);
      }
      Px.rect(c, x, y + 30, 64, 2, Palette.woodDark);
    });
    final k = t % 3.4;
    // Cubilete: abajo agitándose, luego sube y vuelve.
    double lift = 0;
    var shake = 0;
    if (k < 1.2) {
      shake = (math.sin(k * 24) * 1.5).round();
    } else if (k < 1.5) {
      lift = (k - 1.2) / 0.3 * 24;
    } else if (k < 2.8) {
      lift = 24;
    } else if (k < 3.1) {
      lift = (3.1 - k) / 0.3 * 24;
    }
    // Abajo, la boca queda por debajo de los dados y los tapa del todo.
    final cx = (x + 32 + shake).roundToDouble(); // centro
    final cy = (y + 54 - lift).roundToDouble(); // boca
    // Dos dados en perspectiva, como los del icono, centrados bajo el
    // cubilete. Solo se ve lo que queda por debajo de la boca: así nunca
    // asoman por los lados del cuenco.
    if (lift > 0) {
      c.save();
      c.clipRect(Rect.fromLTRB(x, cy, x + 64, y + 56));
      _still(c, 'dados', x + 17, y + 34, (c, x, y) {
        _sprite(c, x, y, _dieOne);
        _sprite(c, x + 13, y + 4, _dieFive);
      });
      c.restore();
    }
    // Cuenco boca abajo: más ancho abajo, con un aro dorado y brillo.
    _still(c, 'cubilete', cx, cy, _cup);
  }

  static void _cup(Canvas c, double cx, double cy) {
    const rows = 26;
    for (var r = 0; r < rows; r++) {
      final f = r / (rows - 1);
      final half = (9 + 7 * math.sqrt(f)).round();
      final ry = cy - rows + r;
      Px.rect(c, cx - half - 1, ry, half * 2 + 2, 1, Palette.ink);
      if (r == 0) continue;
      Px.rect(c, cx - half, ry, half * 2, 1, Palette.wood);
      Px.rect(c, cx - half + 2, ry, 3, 1, Palette.woodLight);
      if (r == 15 || r == 16) {
        Px.rect(c, cx - half, ry, half * 2, 1, Palette.goldDark);
      }
    }
    Px.rect(c, cx - 7, cy - rows - 1, 14, 1, Palette.ink);
    Px.rect(c, cx - 17, cy, 34, 2, Palette.ink); // borde de la boca
    Px.rect(c, cx - 16, cy, 32, 1, Palette.woodLight);
  }

  /// Dados pixel en perspectiva (17×16), un carácter por píxel:
  /// k tinta, p papel, l/g caras en sombra, y bisel, r/o/d el uno rojo.
  static const _dieOne = [
    '.......kkk.......',
    '.....kkyyykk.....',
    '...kkyypppyykk...',
    '.kkyypporrppyykk.',
    'kyyppprrrrrpppyyk',
    'kpppppprrdppppllk',
    'kllpppppppppllggk',
    'kllllpppppllggggk',
    'kllklllpplggggggk',
    'kllllllllgkgggggk',
    'kllllllllgggkgggk',
    'kllllllllgggggkgk',
    '.kklllkllgggggkk.',
    '...kkllllgggkk...',
    '.....kkllgkk.....',
    '.......kkk.......',
  ];

  static const _dieFive = [
    '.......kkk.......',
    '.....kkyyykk.....',
    '...kkyykkkyykk...',
    '.kkyypppppppyykk.',
    'kyypkkpkkkpkkpyyk',
    'kpppppppppppppllk',
    'kllppppkkkppllkgk',
    'kllllpppppllggggk',
    'kllklllpplkgggkgk',
    'klllllkllgggggggk',
    'kllllllllgkgggkgk',
    'kllklllllgggggggk',
    '.kklllkllgkgggkk.',
    '...kkllllgggkk...',
    '.....kkllgkk.....',
    '.......kkk.......',
  ];

  static final _spriteColors = {
    'k': Palette.ink,
    'p': Palette.paper,
    'l': Palette.greyLight,
    'g': Palette.grey,
    'y': Palette.goldLight,
    'r': Palette.lantern,
    'o': Palette.lanternGlow,
    'd': Palette.lanternDark,
  };

  static void _sprite(Canvas c, double x, double y, List<String> rows) {
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      var i = 0;
      while (i < row.length) {
        final ch = row[i];
        var j = i + 1;
        while (j < row.length && row[j] == ch) {
          j++;
        }
        final color = _spriteColors[ch];
        if (color != null) {
          Px.rect(c, x + i, y + r, (j - i).toDouble(), 1, color);
        }
        i = j;
      }
    }
  }
}
