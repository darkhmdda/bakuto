import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/sound.dart';
import '../bakuto_game.dart';
import 'chip_counter.dart';
import 'pixel_button.dart';
import 'pixel_draw.dart';

/// Selector de apuesta común: [−] APUESTA 50 [+] con pasos fijos.
///
/// Nunca ofrece más de lo que hay en el monedero: si el saldo baja, la apuesta
/// baja al paso más alto que se puede pagar.
class BetSelector extends PositionComponent with HasGameReference<BakutoGame> {
  BetSelector({
    required this.steps,
    super.position,
    double width = 232,
    this.label = 'APUESTA',
  }) : super(size: Vector2(width, 22));

  final List<int> steps;

  /// Lo que se elige: APUESTA, PRECIO...
  final String label;
  int _index = 0;
  bool enabled = true;

  late final PixelButton _minus;
  late final PixelButton _plus;
  final _label = PixelFont.body(color: Palette.grey);
  final _value = PixelFont.body(color: Palette.goldLight);

  /// Apuesta elegida, o 0 si el saldo no llega ni al paso más bajo.
  int get value {
    final affordable = _affordableIndex;
    return affordable < 0 ? 0 : steps[_index.clamp(0, affordable)];
  }

  int get _affordableIndex =>
      steps.lastIndexWhere((s) => s <= game.wallet.balance);

  @override
  Future<void> onLoad() async {
    _minus = PixelButton(
      label: '-',
      size: Vector2(36, 22),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: () => _move(-1),
    );
    _plus = PixelButton(
      label: '+',
      size: Vector2(36, 22),
      position: Vector2(size.x - 36, 0),
      color: Palette.wood,
      sound: Sfx.chipsHandle,
      onPressed: () => _move(1),
    );
    addAll([_minus, _plus]);
  }

  void _move(int d) {
    if (!enabled) return;
    _index = (_index.clamp(0, _affordableIndex) + d).clamp(
      0,
      _affordableIndex < 0 ? 0 : _affordableIndex,
    );
  }

  @override
  void update(double dt) {
    final top = _affordableIndex;
    if (top >= 0 && _index > top) _index = top;
    _minus.enabled = enabled && _index > 0;
    _plus.enabled = enabled && _index < top;
  }

  @override
  void render(Canvas canvas) {
    Px.box(canvas, 40, 0, size.x - 80, size.y - 1, fill: Palette.ink);
    final cx = size.x / 2;
    _label.render(
      canvas,
      label,
      Vector2(cx - 4, 11),
      anchor: Anchor.centerRight,
    );
    _value.render(
      canvas,
      formatChips(value),
      Vector2(cx + 4, 11),
      anchor: Anchor.centerLeft,
    );
  }
}
