import 'dart:math' as math;

import 'package:flame_audio/flame_audio.dart';

import 'settings.dart';

/// Efectos de sonido del juego. Cada uno tiene varias variantes que se
/// eligen al azar para que no suene siempre igual. Los de Kenney están en
/// `kenney_casino/`; los propios (`tool/efectos.py`), en `efectos/`.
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
  diceThrow('dice-throw', 3),

  // Propios.
  /// La bola rodando por la pista hasta caer en la casilla (3,4 s).
  ruletaGiro('ruleta-giro', 1, own: true),

  /// Zumbido de los rodillos; suena en bucle con [SoundPlayer.loop].
  rodillos('rodillos', 1, own: true),
  rodilloPara('rodillo-para', 1, own: true),
  premio('premio', 1, own: true),
  premioGordo('premio-gordo', 1, own: true),
  bola('bola', 3, own: true),
  acierto('acierto', 1, own: true),
  rascar('rascar', 3, own: true),
  turno('turno', 1, own: true),
  cubilete('cubilete', 1, own: true),
  repartir('repartir', 2, own: true),
  puerta('puerta', 1, own: true);

  const Sfx(this.base, this.variants, {this.own = false});

  final String base;
  final int variants;
  final bool own;

  String get dir => own ? 'efectos/' : 'kenney_casino/';

  /// Rutas dentro de `assets/audio/`.
  List<String> get files => [
    if (variants == 1)
      '$dir$base.ogg'
    else
      for (var i = 1; i <= variants; i++) '$dir$base-$i.ogg',
  ];
}

/// Reproduce efectos. La implementación silenciosa se usa en los tests.
abstract interface class SoundPlayer {
  Future<void> preload();
  void play(Sfx sfx, {double volume});

  /// Hace sonar [sfx] en bucle hasta [stop] o [stopAll].
  void loop(Sfx sfx, {double volume});

  /// Corta [sfx] si está sonando.
  void stop(Sfx sfx);

  /// Corta todo: al salir de una mesa no debe seguir sonando nada.
  void stopAll();
}

class SilentSoundPlayer implements SoundPlayer {
  const SilentSoundPlayer();
  @override
  Future<void> preload() async {}
  @override
  void play(Sfx sfx, {double volume = 1}) {}
  @override
  void loop(Sfx sfx, {double volume = 1}) {}
  @override
  void stop(Sfx sfx) {}
  @override
  void stopAll() {}
}

/// Registra lo que se pide sonar; para los tests.
class RecordingSoundPlayer implements SoundPlayer {
  final List<Sfx> played = [];
  final Set<Sfx> looping = {};
  int stopAllCalls = 0;

  @override
  Future<void> preload() async {}
  @override
  void play(Sfx sfx, {double volume = 1}) => played.add(sfx);
  @override
  void loop(Sfx sfx, {double volume = 1}) => looping.add(sfx);
  @override
  void stop(Sfx sfx) => looping.remove(sfx);
  @override
  void stopAll() {
    stopAllCalls++;
    looping.clear();
  }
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

/// Sonidos CC0 de Kenney (assets/audio/kenney_casino) y propios
/// (assets/audio/efectos) con flame_audio.
///
/// Cada archivo tiene un único reproductor de baja latencia que se crea una
/// vez y se reutiliza. Si un sonido todavía se está lanzando cuando llega
/// otro igual, el nuevo se descarta: nunca se forma una cola de sonidos
/// atrasados ni se satura la comunicación con Android.
class KenneySoundPlayer implements SoundPlayer {
  KenneySoundPlayer(this._settings, {math.Random? random})
    : _random = random ?? math.Random();

  final Settings _settings;
  final math.Random _random;
  final _gate = SfxGate();
  final _clock = Stopwatch()..start();
  final Map<String, _Voice> _voices = {};

  @override
  Future<void> preload() async {
    await FlameAudio.audioCache.loadAll([
      for (final sfx in Sfx.values)
        for (final f in sfx.files) f,
    ]);
    for (final sfx in Sfx.values) {
      for (final f in sfx.files) {
        await _voice(f, looping: sfx == Sfx.rodillos).ready();
      }
    }
  }

  _Voice _voice(String file, {bool looping = false}) =>
      _voices.putIfAbsent(file, () => _Voice(file, looping: looping));

  @override
  void play(Sfx sfx, {double volume = 1}) {
    if (!_settings.sound) return;
    if (!_gate.allow(sfx, _clock.elapsed)) return;
    final files = sfx.files;
    _voice(files[_random.nextInt(files.length)]).play(volume);
  }

  @override
  void loop(Sfx sfx, {double volume = 1}) {
    if (!_settings.sound) return;
    _voice(sfx.files.first, looping: true).play(volume);
  }

  @override
  void stop(Sfx sfx) {
    for (final f in sfx.files) {
      _voices[f]?.stop();
    }
  }

  @override
  void stopAll() {
    for (final v in _voices.values) {
      v.stop();
    }
  }
}

final AudioContext _context = AudioContextConfig(
  focus: AudioContextConfigFocus.mixWithOthers,
).build();

/// Un reproductor fijo para un archivo de efecto.
class _Voice {
  _Voice(this.file, {this.looping = false});

  final String file;
  final bool looping;
  AudioPlayer? _player;
  Future<AudioPlayer>? _creating;
  double? _volume;
  bool _busy = false;

  Future<AudioPlayer> ready() => _creating ??= _create();

  Future<AudioPlayer> _create() async {
    final p = AudioPlayer()..audioCache = FlameAudio.audioCache;
    // Como flame_audio: el efecto se mezcla con la música, no la interrumpe.
    await p.setAudioContext(_context);
    await p.setReleaseMode(looping ? ReleaseMode.loop : ReleaseMode.stop);
    // El bucle va por el reproductor normal, que lo encadena sin cortes.
    if (!looping) await p.setPlayerMode(PlayerMode.lowLatency);
    await p.setSource(AssetSource(file));
    return _player = p;
  }

  /// Cuenta las peticiones: un `stop` invalida un `play` aún en marcha.
  int _serial = 0;

  void stop() {
    _serial++;
    final p = _player;
    if (p == null) return;
    p.stop().catchError((_) {});
  }

  void play(double volume) {
    if (_busy) return; // aún lanzando el anterior: no se encola
    _busy = true;
    final serial = ++_serial;
    () async {
      try {
        final p = _player ?? await ready();
        await p.stop();
        if (_volume != volume) {
          await p.setVolume(volume);
          _volume = volume;
        }
        if (serial != _serial) return; // lo cortaron mientras arrancaba
        await p.resume();
      } catch (_) {
        // Un fallo de audio nunca debe romper la partida.
      } finally {
        _busy = false;
      }
    }();
  }
}
