import 'dart:ui';

import 'package:flame/game.dart';

import '../core/pixel.dart';
import '../core/progress.dart';
import '../core/settings.dart';
import '../core/sound.dart';
import '../core/storage.dart';
import '../core/wallet.dart';
import 'scenes/about_scene.dart';
import 'scenes/achievements_scene.dart';
import 'scenes/baccarat_scene.dart';
import 'scenes/blackjack_scene.dart';
import 'scenes/chohan_scene.dart';
import 'scenes/credits_scene.dart';
import 'scenes/disclaimer_scene.dart';
import 'scenes/holdem_scene.dart';
import 'scenes/keno_scene.dart';
import 'scenes/lobby_scene.dart';
import 'scenes/scratch_scene.dart';
import 'scenes/settings_scene.dart';
import 'scenes/roulette_scene.dart';
import 'scenes/slots_scene.dart';
import 'scenes/video_poker_scene.dart';
import 'ui/effects.dart';

/// Juego raíz. Su tamaño es el del lienzo pixel (desde 240×480); el escalado
/// entero a la pantalla lo hace [PixelViewport].
class BakutoGame extends FlameGame {
  BakutoGame({
    required this.wallet,
    required this.settings,
    this.sounds = const SilentSoundPlayer(),
    Progress? progress,
  }) : progress = progress ?? Progress(MemoryStore());

  final Wallet wallet;
  final Settings settings;
  final SoundPlayer sounds;

  /// Estadísticas, logros y rango.
  final Progress progress;
  late final RouterComponent router;

  /// Píxeles físicos por píxel del juego (lo fija la app al colocar el
  /// lienzo). Sirve para desplazar listas con suavidad, a píxel físico.
  int pixelScale = 1;

  /// Inicio de la zona segura de 480 px dentro del lienzo.
  double get safeTop => ((size.y - kBaseHeight) / 2).floorToDouble();

  @override
  Color backgroundColor() => Palette.night;

  @override
  Future<void> onLoad() async {
    router = RouterComponent(
      initialRoute: settings.disclaimerAccepted ? 'lobby' : 'disclaimer',
      routes: {
        'disclaimer': Route(DisclaimerScene.new, maintainState: false),
        'lobby': Route(LobbyScene.new),
        // Conserva la ronda en curso si sales al vestíbulo y vuelves.
        'blackjack': Route(BlackjackScene.new),
        'slots': Route(SlotsScene.new),
        'roulette': Route(RouletteScene.new),
        'videopoker': Route(VideoPokerScene.new),
        'scratch': Route(ScratchScene.new),
        'holdem': Route(HoldemScene.new, maintainState: false),
        'chohan': Route(ChohanScene.new),
        'baccarat': Route(BaccaratScene.new),
        'keno': Route(KenoScene.new),
        'settings': Route(SettingsScene.new, maintainState: false),
        'credits': Route(CreditsScene.new, maintainState: false),
        'about': Route(AboutScene.new, maintainState: false),
        'logros': Route(AchievementsScene.new, maintainState: false),
      },
    );
    add(router);
    add(_fade);
    add(toast);
  }

  /// Avisos de logros y rangos.
  late final toast = AchievementToast(
    onShow: (item) =>
        sounds.play(item.rank ? Sfx.rango : Sfx.logro, volume: 0.7),
  );

  /// Cierra una ronda: estadísticas, logros nuevos (con su aviso) y rango.
  void recordRound(RoundEvent e) {
    final r = progress.record(e);
    for (final a in r.achievements) {
      toast.show(ToastItem('¡LOGRO DESBLOQUEADO!', a.title));
    }
    final up = r.rankUp;
    if (up != null) {
      toast.show(ToastItem('¡SUBES DE RANGO!', up.title, rank: true));
    }
  }

  final _fade = SceneFade();
  String? _route;

  @override
  void update(double dt) {
    super.update(dt);
    // Cada cambio de pantalla aparece con un fundido tramado.
    final name = router.currentRoute.name;
    if (_route != null && name != _route) _fade.start();
    _route = name;
  }

  /// Botón "atrás" de Android. Devuelve `true` si lo gestionó el juego.
  bool handleBack() {
    if (router.canPop()) {
      goBack();
      return true;
    }
    return false;
  }

  /// Vuelve a la pantalla anterior cortando los sonidos de la mesa que se
  /// deja (un cubilete o una ruleta no deben seguir sonando en el vestíbulo).
  /// Sonido de cobrar: fichas y, si se gana algo, una melodía corta (la
  /// grande cuando lo cobrado llega a 10 veces lo apostado).
  void celebrate(int payout, int stake) {
    if (payout <= 0) return;
    sounds.play(Sfx.chipsStack);
    if (payout <= stake) return; // recuperar la apuesta no es un premio
    fanfare(big: payout >= 10 * stake);
  }

  /// Melodía de premio y lluvia de fichas.
  void fanfare({bool big = false}) {
    sounds.play(big ? Sfx.premioGordo : Sfx.premio, volume: 0.7);
    if (big) sounds.play(Sfx.monedas, volume: 0.6);
    if (isMounted) add(CoinBurst(count: big ? 40 : 14));
  }

  void goBack() {
    sounds.stopAll();
    router.pop();
  }
}
