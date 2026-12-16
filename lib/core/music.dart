import 'package:flame_audio/flame_audio.dart';

import 'settings.dart';

/// Música de fondo: un bucle propio (`tool/musica.py`) que suena mientras el
/// ajuste MÚSICA esté en SÍ. Se pausa sola cuando la app pasa a segundo plano
/// y vuelve al abrirla.
class BackgroundMusic {
  BackgroundMusic(this._settings);

  static const track = 'musica/garito.ogg';
  static const volume = 0.35;

  final Settings _settings;
  bool _started = false;

  /// Empieza a escuchar el ajuste y pone la música si toca.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await FlameAudio.bgm.initialize();
    _settings.addListener(_sync);
    await _sync();
  }

  Future<void> _sync() async {
    try {
      final playing = FlameAudio.bgm.isPlaying;
      if (_settings.music && !playing) {
        await FlameAudio.bgm.play(track, volume: volume);
      } else if (!_settings.music && playing) {
        await FlameAudio.bgm.stop();
      }
    } catch (_) {
      // Si el móvil no puede reproducirla, el juego sigue en silencio.
    }
  }
}
