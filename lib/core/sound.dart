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

/// Decide si un efecto puede sonar ya: como mucho uno de cada tipo cada
/// [minGap]. Así, tocar muy rápido no amontona sonidos.
class SfxGate {
  SfxGate({this.minGap = const Duration(milliseconds: 60)});

  final Duration minGap;
  final Map<Sfx, Duration> _last = {};

  bool allow(Sfx sfx, Duration now) {
    final last = _last[sfx];
    if (last != null && now - last < minGap) return false;
    _last[sfx] = now;
    return true;
  }
}

/// Sonidos CC0 de Kenney (assets/audio/kenney_casino) con flame_audio.
///
/// Cada archivo tiene un único reproductor de baja latencia que se crea una
/// vez y se reutiliza. Si un sonido todavía se está lanzando cuando llega
/// otro igual, el nuevo se descarta: nunca se forma una cola de sonidos
/// atrasados ni se satura la comunicación con Android.
class KenneySoundPlayer implements SoundPlayer {
  KenneySoundPlayer(this._settings, {math.Random? random})
    : _random = random ?? math.Random();

  static const _dir = 'kenney_casino/';

  final Settings _settings;
  final math.Random _random;
  final _gate = SfxGate();
  final _clock = Stopwatch()..start();
  final Map<String, _Voice> _voices = {};

  @override
  Future<void> preload() async {
    await FlameAudio.audioCache.loadAll([
      for (final sfx in Sfx.values)
        for (final f in sfx.files) '$_dir$f',
    ]);
    for (final sfx in Sfx.values) {
      for (final f in sfx.files) {
        await _voice(f).ready();
      }
    }
  }

  _Voice _voice(String file) => _voices.putIfAbsent(file, () => _Voice(file));

  @override
  void play(Sfx sfx, {double volume = 1}) {
    if (!_settings.sound) return;
    if (!_gate.allow(sfx, _clock.elapsed)) return;
    final files = sfx.files;
    _voice(files[_random.nextInt(files.length)]).play(volume);
  }
}

final AudioContext _context = AudioContextConfig(
  focus: AudioContextConfigFocus.mixWithOthers,
).build();

/// Un reproductor fijo para un archivo de efecto.
class _Voice {
  _Voice(this.file);

  final String file;
  AudioPlayer? _player;
  Future<AudioPlayer>? _creating;
  double? _volume;
  bool _busy = false;

  Future<AudioPlayer> ready() => _creating ??= _create();

  Future<AudioPlayer> _create() async {
    final p = AudioPlayer()..audioCache = FlameAudio.audioCache;
    // Como flame_audio: el efecto se mezcla con la música, no la interrumpe.
    await p.setAudioContext(_context);
    await p.setReleaseMode(ReleaseMode.stop);
    await p.setPlayerMode(PlayerMode.lowLatency);
    await p.setSource(AssetSource('${KenneySoundPlayer._dir}$file'));
    return _player = p;
  }

  void play(double volume) {
    if (_busy) return; // aún lanzando el anterior: no se encola
    _busy = true;
    () async {
      try {
        final p = _player ?? await ready();
        await p.stop();
        if (_volume != volume) {
          await p.setVolume(volume);
          _volume = volume;
        }
        await p.resume();
      } catch (_) {
        // Un fallo de audio nunca debe romper la partida.
      } finally {
        _busy = false;
      }
    }();
  }
}
