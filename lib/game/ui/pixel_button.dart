import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/services.dart';

import '../../core/pixel.dart';
import '../../core/sound.dart';
import '../bakuto_game.dart';
import 'pixel_draw.dart';

/// Botón pixel: borde de 1 px, sombra de 1 px y "hundido" al pulsar.
class PixelButton extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  PixelButton({
    required this.label,
    required this.onPressed,
    this.sound = Sfx.click,
    super.position,
    Vector2? size,
    this.color = Palette.lantern,
    this.enabled = true,
    this.badge,
  }) : super(size: size ?? Vector2(120, 20));

  final VoidCallback onPressed;

  /// Efecto al pulsar; `null` para ninguno.
  final Sfx? sound;
  final Color color;
  final String? badge;
  bool enabled;

  String label;

  bool _pressed = false;

  late final TextPaint _text = PixelFont.body();
  late final TextPaint _textDisabled = PixelFont.body(color: Palette.grey);
  late final TextPaint _badgeText = PixelFont.body(color: Palette.ink);

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    final dy = _pressed ? 1 : 0;

    if (!_pressed) Px.rect(canvas, 1, h - 1, w - 1, 1, Palette.ink); // sombra
    Px.box(
      canvas,
      0,
      dy,
      w,
      h - 1,
      fill: enabled ? color : Palette.dusk,
      highlight: enabled ? Palette.lanternGlow : Palette.grey,
    );

    final paint = enabled ? _text : _textDisabled;
    paint.render(
      canvas,
      label,
      Vector2((w / 2).roundToDouble(), ((h - 1) / 2 + dy).roundToDouble()),
      anchor: Anchor.center,
    );

    if (badge != null) {
      final bw = badge!.length * 6.0 + 4;
      Px.box(canvas, w - bw - 2, dy + 2, bw, 10, fill: Palette.gold);
      _badgeText.render(
        canvas,
        badge!,
        Vector2(w - bw / 2 - 2, dy + 7),
        anchor: Anchor.center,
      );
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (enabled) _pressed = true;
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!_pressed) return;
    _pressed = false;
    if (game.settings.vibration) HapticFeedback.selectionClick();
    // Primero la acción: así, al activar el sonido en Ajustes, ya se oye.
    onPressed();
    if (sound != null) game.sounds.play(sound!, volume: 0.6);
  }

  @override
  void onTapCancel(TapCancelEvent event) => _pressed = false;
}
