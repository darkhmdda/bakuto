import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/version.dart';
import '../bakuto_game.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

class SettingsScene extends Component with HasGameReference<BakutoGame> {
  late PixelButton _sound;
  late PixelButton _music;
  late PixelButton _vibration;

  @override
  Future<void> onLoad() async {
    final top = game.safeTop;
    final w = game.size.x;
    final s = game.settings;
    const bw = 190.0;
    final x = (w - bw) / 2;

    add(NightBackdrop(lanterns: false));
    add(
      TextComponent(
        text: '設定 · AJUSTES',
        textRenderer: PixelFont.title(color: Palette.goldLight),
        anchor: Anchor.center,
        position: Vector2(w / 2, top + 60),
      ),
    );

    _sound = PixelButton(
      label: '',
      size: Vector2(bw, 22),
      position: Vector2(x, top + 100),
      color: Palette.wood,
      onPressed: () => s.sound = !s.sound,
    );
    _music = PixelButton(
      label: '',
      size: Vector2(bw, 22),
      position: Vector2(x, top + 128),
      color: Palette.wood,
      onPressed: () => s.music = !s.music,
    );
    _vibration = PixelButton(
      label: '',
      size: Vector2(bw, 22),
      position: Vector2(x, top + 156),
      color: Palette.wood,
      onPressed: () => s.vibration = !s.vibration,
    );
    addAll([
      _sound,
      _music,
      _vibration,
      PixelButton(
        label: 'ACERCA DE',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 200),
        color: Palette.wood,
        onPressed: () => game.router.pushNamed('about'),
      ),
      PixelButton(
        label: 'VER AVISO',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 228),
        color: Palette.wood,
        onPressed: () => game.router.pushNamed('disclaimer'),
      ),
      PixelButton(
        label: 'CRÉDITOS Y LICENCIAS',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 256),
        color: Palette.wood,
        onPressed: () => game.router.pushNamed('credits'),
      ),
      PixelButton(
        label: 'VOLVER',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 300),
        onPressed: game.router.pop,
      ),
      TextComponent(
        text: 'VERSIÓN ${kAppVersion.toUpperCase()}',
        textRenderer: PixelFont.body(color: Palette.grey),
        anchor: Anchor.bottomCenter,
        position: Vector2(w / 2, top + kBaseHeight - 8),
      ),
    ]);
  }

  @override
  void update(double dt) {
    _sound.label = 'SONIDO: ${game.settings.sound ? 'SÍ' : 'NO'}';
    _music.label = 'MÚSICA: ${game.settings.music ? 'SÍ' : 'NO'}';
    _vibration.label = 'VIBRACIÓN: ${game.settings.vibration ? 'SÍ' : 'NO'}';
  }
}
