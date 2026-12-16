import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../bakuto_game.dart';

/// Lista que se desliza con el dedo y sigue con inercia al soltar. El
/// contenido se mueve a píxel físico (no a píxel del juego, que en un móvil
/// son 3 o 4 físicos y daba saltos): todo se mueve junto y sigue nítido.
mixin PixelScroll
    on PositionComponent, HasGameReference<BakutoGame>, DragCallbacks {
  double scroll = 0;

  /// Velocidad del desplazamiento (píxeles del juego por segundo).
  double velocity = 0;
  bool _dragging = false;
  double _clock = 0;
  double _lastDrag = 0;

  /// Alto total del contenido.
  double get contentHeight;

  double get maxScroll => math.max(0, contentHeight - size.y);

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _dragging = true;
    velocity = 0;
    _lastDrag = _clock;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    final dy = -event.localDelta.y;
    scroll = (scroll + dy).clamp(0, maxScroll);
    // Velocidad suavizada; varios eventos en el mismo fotograma cuentan como
    // un intervalo mínimo para no disparar la cifra.
    final dt = math.max(1 / 120, _clock - _lastDrag);
    velocity = 0.6 * (dy / dt) + 0.4 * velocity;
    _lastDrag = _clock;
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _dragging = false;
    // Si el dedo se paró antes de soltar, no hay inercia.
    if (_clock - _lastDrag > 0.08) velocity = 0;
    velocity = velocity.clamp(-1500, 1500);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _dragging = false;
    velocity = 0;
  }

  @override
  void update(double dt) {
    _clock += dt;
    if (_dragging || velocity == 0) return;
    final next = scroll + velocity * dt;
    scroll = next.clamp(0, maxScroll);
    velocity *= math.exp(-3.5 * dt);
    if (velocity.abs() < 6 || scroll != next) velocity = 0;
  }

  /// Recorta a la caja de la lista y desplaza; cerrar con `canvas.restore()`.
  void beginScroll(Canvas c) {
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, size.x, size.y));
    final k = game.pixelScale;
    c.translate(0, -(scroll * k).roundToDouble() / k);
  }
}
