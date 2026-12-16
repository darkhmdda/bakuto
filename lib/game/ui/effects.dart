import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import 'pixel_draw.dart';

/// El router de Flame se dibuja con la prioridad máxima; los efectos que
/// van por encima de todas las pantallas usan la misma y se añaden después.
const int kOverlayPriority = 0x7FFFFFFF;

/// Persianas de tinta que se abren al cambiar de pantalla (0,3 s): un corte
/// seco se ve brusco y una animación pixel encaja con el resto del juego.
/// Solo dibuja; no recibe toques.
class SceneBlinds extends PositionComponent with HasGameReference {
  SceneBlinds() : super(priority: kOverlayPriority);

  static const duration = 0.3;
  static const bands = 12;

  double _t = duration;

  bool get running => _t < duration;

  void start() => _t = 0;

  @override
  void update(double dt) {
    if (_t < duration) _t += dt;
  }

  @override
  void render(Canvas canvas) {
    if (_t >= duration) return;
    final w = game.size.x;
    final h = game.size.y;
    final bandH = (h / bands).ceilToDouble();
    for (var i = 0; i < bands; i++) {
      // Cada banda se abre un poco después que la de arriba.
      final p = ((_t / duration) * 1.6 - i * 0.6 / bands).clamp(0.0, 1.0);
      final cover = (bandH * (1 - p)).roundToDouble();
      if (cover > 0) Px.rect(canvas, 0, i * bandH, w, cover, Palette.ink);
    }
  }
}

/// Lluvia de fichas al cobrar un premio: saltan desde el centro y caen.
class CoinBurst extends PositionComponent with HasGameReference {
  CoinBurst({required this.count, math.Random? random})
    : _random = random ?? math.Random(),
      super(priority: kOverlayPriority);

  final int count;
  final math.Random _random;
  final List<_Coin> _coins = [];
  double _t = 0;

  static const life = 1.6;

  @override
  Future<void> onLoad() async {
    final w = game.size.x;
    final h = game.size.y;
    for (var i = 0; i < count; i++) {
      _coins.add(
        _Coin(
          x: w / 2 + (_random.nextDouble() - 0.5) * 40,
          y: h * 0.55,
          vx: (_random.nextDouble() - 0.5) * 320,
          vy: -200 - _random.nextDouble() * 260,
          delay: _random.nextDouble() * 0.25,
        ),
      );
    }
  }

  @override
  void update(double dt) {
    _t += dt;
    for (final c in _coins) {
      if (_t < c.delay) continue;
      c.vy += 520 * dt;
      c.x += c.vx * dt;
      c.y += c.vy * dt;
    }
    if (_t >= life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final c in _coins) {
      if (_t < c.delay) continue;
      // Las fichas "giran": a ratos se ven de canto (más estrechas).
      final edge = ((_t * 10 + c.delay * 30).floor() % 4) == 2;
      if (edge) {
        Px.rect(canvas, c.x.round() + 2, c.y.round(), 3, 7, Palette.goldDark);
        Px.rect(canvas, c.x.round() + 3, c.y.round() + 1, 1, 5, Palette.gold);
      } else {
        Px.coin(canvas, c.x.round(), c.y.round());
      }
    }
  }
}

class _Coin {
  _Coin({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.delay,
  });

  double x, y, vx, vy;
  final double delay;
}

/// Cartel que baja desde arriba al desbloquear un logro o subir de rango.
/// Si llegan varios, salen uno detrás de otro. Solo dibuja; no recibe
/// toques.
class AchievementToast extends PositionComponent with HasGameReference {
  AchievementToast({required this.onShow}) : super(priority: kOverlayPriority);

  /// Se llama al empezar a enseñar cada cartel (para su sonido).
  final void Function(ToastItem item) onShow;

  final List<ToastItem> _queue = [];
  ToastItem? _current;
  double _t = 0;

  /// Espera antes del primero: así no pisa la melodía del premio.
  double _wait = 0;

  static const slide = 0.25;
  static const hold = 2.4;
  static const double w = 200;
  static const double h = 34;

  final _head = PixelFont.body(color: Palette.goldLight);
  final _title = PixelFont.body();

  List<ToastItem> get pending => [?_current, ..._queue];

  void show(ToastItem item) {
    if (_current == null && _queue.isEmpty) _wait = 0.6;
    _queue.add(item);
  }

  @override
  void update(double dt) {
    if (_current == null) {
      if (_queue.isEmpty) return;
      _wait -= dt;
      if (_wait > 0) return;
      _current = _queue.removeAt(0);
      _t = 0;
      onShow(_current!);
      return;
    }
    _t += dt;
    if (_t >= hold + 2 * slide) _current = null;
  }

  @override
  void render(Canvas canvas) {
    final item = _current;
    if (item == null) return;
    final k = _t < slide
        ? _t / slide
        : (_t > hold + slide ? 1 - (_t - hold - slide) / slide : 1.0);
    final top = ((game.size.y - kBaseHeight) / 2).floorToDouble();
    final x = ((game.size.x - w) / 2).floorToDouble();
    final y = (top + 4 - (1 - k) * (h + 8)).roundToDouble();
    Px.rect(canvas, x + 1, y + h, w - 1, 1, Palette.ink);
    Px.box(
      canvas,
      x,
      y,
      w,
      h,
      fill: Palette.woodDark,
      border: Palette.gold,
      highlight: Palette.goldLight,
    );
    _medal(canvas, x + 6, y + 6, item.rank);
    _head.render(canvas, item.heading, Vector2(x + 34, y + 7));
    _title.render(canvas, item.title, Vector2(x + 34, y + 19));
  }

  /// Medalla de 22×22: dorada para los logros, roja para los rangos.
  void _medal(Canvas c, double x, double y, bool rank) {
    final main = rank ? Palette.lantern : Palette.gold;
    final dark = rank ? Palette.lanternDark : Palette.goldDark;
    // Cinta.
    Px.rect(c, x + 5, y, 4, 7, Palette.neonCyan);
    Px.rect(c, x + 13, y, 4, 7, Palette.neonPink);
    Px.disc(c, x + 11, y + 13, 8, Palette.ink);
    Px.disc(c, x + 11, y + 13, 7, dark);
    Px.disc(c, x + 11, y + 13, 5, main);
    Px.rect(c, x + 8, y + 10, 2, 2, Palette.goldLight);
    // Estrella sencilla.
    Px.rect(c, x + 10, y + 10, 3, 7, Palette.paper);
    Px.rect(c, x + 8, y + 12, 7, 3, Palette.paper);
  }
}

/// Un aviso del cartel.
class ToastItem {
  const ToastItem(this.heading, this.title, {this.rank = false});

  final String heading;
  final String title;
  final bool rank;
}
