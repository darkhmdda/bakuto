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
