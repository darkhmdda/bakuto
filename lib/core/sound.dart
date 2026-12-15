import 'dart:math' as math;

import 'package:flame_audio/flame_audio.dart';

import 'settings.dart';

/// Efectos de sonido del juego. Cada uno tiene varias variantes que se
/// eligen al azar para que no suene siempre igual.
enum Sfx {
  /// Pulsar un botón: una ficha que se apoya en el tapete.
  click('chip-lay', 3),
  chipsStack('chips-stack', 6),
  chipsHandle('chips-handle', 6),
  chipsCollide('chips-collide', 4),
  cardPlace('card-place', 4),
  cardSlide('card-slide', 8),
  cardShove('card-shove', 4),
  cardFan('card-fan', 2),
  cardShuffle('card-shuffle', 1),
  diceShake('dice-shake', 3),
  diceThrow('dice-throw', 3);

  const Sfx(this.base, this.variants);

  final String base;
  final int variants;

  List<String> get files => [
    if (variants == 1)
      '$base.ogg'
    else
      for (var i = 1; i <= variants; i++) '$base-$i.ogg',
  ];
}

/// Reproduce efectos. La implementación silenciosa se usa en los tests.
abstract interface class SoundPlayer {
  Future<void> preload();
  void play(Sfx sfx, {double volume});
}

class SilentSoundPlayer implements SoundPlayer {
  const SilentSoundPlayer();
  @override
  Future<void> preload() async {}
  @override
  void play(Sfx sfx, {double volume = 1}) {}
}

/// Sonidos CC0 de Kenney (assets/audio/kenney_casino) con flame_audio.
class KenneySoundPlayer implements SoundPlayer {
  KenneySoundPlayer(this._settings, {math.Random? random})
    : _random = random ?? math.Random();

  static const _dir = 'kenney_casino/';

  final Settings _settings;
  final math.Random _random;

  @override
  Future<void> preload() => FlameAudio.audioCache.loadAll([
    for (final sfx in Sfx.values)
      for (final f in sfx.files) '$_dir$f',
  ]);

  @override
  void play(Sfx sfx, {double volume = 1}) {
    if (!_settings.sound) return;
    final files = sfx.files;
    final file = files[_random.nextInt(files.length)];
    // Un fallo de audio nunca debe romper la partida.
    FlameAudio.play('$_dir$file', volume: volume).ignore();
  }
}
