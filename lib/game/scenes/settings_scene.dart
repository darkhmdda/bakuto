import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/version.dart';
import '../bakuto_game.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

class SettingsScene extends Component with HasGameReference<BakutoGame> {
  late PixelButton _sound;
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
        position: Vector2(w / 2, top + 70),
      ),
    );

    _sound = PixelButton(
      label: '',
      size: Vector2(bw, 22),
      position: Vector2(x, top + 120),
      color: Palette.wood,
      onPressed: () => s.sound = !s.sound,
    );
    _vibration = PixelButton(
      label: '',
      size: Vector2(bw, 22),
      position: Vector2(x, top + 150),
      color: Palette.wood,
      onPressed: () => s.vibration = !s.vibration,
    );
    addAll([
      _sound,
      _vibration,
      PixelButton(
        label: 'VER AVISO',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 200),
        color: Palette.wood,
        onPressed: () => game.router.pushNamed('disclaimer'),
      ),
      PixelButton(
        label: 'CRÉDITOS Y LICENCIAS',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 230),
        color: Palette.wood,
        onPressed: () => game.router.pushNamed('credits'),
      ),
      PixelButton(
        label: 'VOLVER',
        size: Vector2(bw, 22),
        position: Vector2(x, top + 290),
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
    _vibration.label = 'VIBRACIÓN: ${game.settings.vibration ? 'SÍ' : 'NO'}';
  }
}
