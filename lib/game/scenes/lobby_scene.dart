import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/sound.dart';
import '../bakuto_game.dart';
import '../ui/chip_counter.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

/// Un juego del vestíbulo. `route == null` significa "todavía no disponible".
typedef GameDoor = ({String label, String? route});

const List<GameDoor> kGameDoors = [
  (label: 'BLACKJACK', route: 'blackjack'),
  (label: 'TRAGAPERRAS', route: 'slots'),
  (label: 'RULETA', route: 'roulette'),
  (label: 'VÍDEO PÓKER', route: null),
  (label: 'RASCA Y GANA', route: null),
  (label: "TEXAS HOLD'EM", route: null),
  (label: 'CHO-HAN', route: null),
];

/// Vestíbulo del garito: cartel de neón, saldo y puertas a los juegos.
class LobbyScene extends Component with HasGameReference<BakutoGame> {
  late PixelButton _refill;

  @override
  Future<void> onLoad() async {
    final top = game.safeTop;
    final w = game.size.x;

    add(NightBackdrop());
    add(ChipCounter(position: Vector2(8, top + 8)));
    add(
      PixelButton(
        label: 'AJUSTES',
        size: Vector2(64, 16),
        position: Vector2(w - 72, top + 8),
        color: Palette.wood,
        onPressed: () => game.router.pushNamed('settings'),
      ),
    );

    add(NeonSign(position: Vector2(w / 2, top + 72)));

    const buttonW = 190.0;
    const buttonH = 22.0;
    const gap = 5.0;
    var y = top + 130;
    for (final door in kGameDoors) {
      final route = door.route;
      add(
        PixelButton(
          label: door.label,
          size: Vector2(buttonW, buttonH),
          position: Vector2((w - buttonW) / 2, y),
          enabled: route != null,
          badge: route == null ? 'PRONTO' : null,
          onPressed: () {
            if (route != null) game.router.pushNamed(route);
          },
        ),
      );
      y += buttonH + gap;
    }

    _refill = PixelButton(
      label: 'RECARGA DIARIA',
      size: Vector2(buttonW, buttonH),
      position: Vector2((w - buttonW) / 2, y + 12),
      color: Palette.goldDark,
      sound: Sfx.chipsStack,
      onPressed: game.wallet.claimDaily,
    );
    add(_refill);

    add(
      TextComponent(
        text: 'SIN DINERO REAL · SOLO +18',
        textRenderer: PixelFont.body(color: Palette.grey),
        anchor: Anchor.bottomCenter,
        position: Vector2(w / 2, top + kBaseHeight - 8),
      ),
    );
  }

  @override
  void update(double dt) {
    _refill.enabled = game.wallet.canClaimDaily;
  }
}

/// Cartel de neón "博徒" con parpadeo ocasional.
class NeonSign extends PositionComponent {
  NeonSign({super.position})
    : super(size: Vector2(132, 76), anchor: Anchor.center);

  final _kanji = PixelFont.title(color: Palette.neonPink, size: 32);
  final _kanjiDim = PixelFont.title(color: Palette.lanternDark, size: 32);
  final _sub = PixelFont.body(color: Palette.neonCyan);
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    // Parpadeo: casi siempre encendido, con cortes breves e irregulares.
    final flicker = math.sin(_t * 13) > 0.97 || (_t % 4.3) < 0.08;
    final border = flicker ? Palette.dusk : Palette.neonPink;

    Px.rect(canvas, 0, 0, size.x, size.y, Palette.ink);
    Px.rect(canvas, 2, 2, size.x - 4, 1, border);
    Px.rect(canvas, 2, size.y - 3, size.x - 4, 1, border);
    Px.rect(canvas, 2, 2, 1, size.y - 4, border);
    Px.rect(canvas, size.x - 3, 2, 1, size.y - 4, border);

    (flicker ? _kanjiDim : _kanji).render(
      canvas,
      '博徒',
      Vector2(size.x / 2, 30),
      anchor: Anchor.center,
    );
    _sub.render(
      canvas,
      'B A K U T O',
      Vector2(size.x / 2, 62),
      anchor: Anchor.center,
    );
  }
}
