import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/pixel.dart';
import '../../core/sound.dart';
import '../bakuto_game.dart';
import '../ui/chip_counter.dart';
import '../ui/game_tile.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

/// Un juego del vestíbulo: su nombre (una o dos líneas), la ruta, la
/// ilustración del puesto y el color de su cortina.
typedef GameDoor = ({
  List<String> lines,
  String route,
  TileArt art,
  Color curtain,
});

const List<GameDoor> kGameDoors = [
  (
    lines: ['BLACKJACK'],
    route: 'blackjack',
    art: TileArt.blackjack,
    curtain: Palette.lantern,
  ),
  (
    lines: ['TRAGA-', 'PERRAS'],
    route: 'slots',
    art: TileArt.slots,
    curtain: Palette.neonPink,
  ),
  (
    lines: ['RULETA'],
    route: 'roulette',
    art: TileArt.roulette,
    curtain: Palette.felt,
  ),
  (
    lines: ['VÍDEO', 'PÓKER'],
    route: 'videopoker',
    art: TileArt.videoPoker,
    curtain: Palette.dusk,
  ),
  (
    lines: ['RASCA', 'Y GANA'],
    route: 'scratch',
    art: TileArt.scratch,
    curtain: Palette.goldDark,
  ),
  (
    lines: ['KENO'],
    route: 'keno',
    art: TileArt.keno,
    curtain: Palette.lanternDark,
  ),
  (
    lines: ['TEXAS', "HOLD'EM"],
    route: 'holdem',
    art: TileArt.holdem,
    curtain: Palette.feltDark,
  ),
  (
    lines: ['BACCARAT'],
    route: 'baccarat',
    art: TileArt.baccarat,
    curtain: Palette.nightBlue,
  ),
  (
    lines: ['CHO-HAN'],
    route: 'chohan',
    art: TileArt.chohan,
    curtain: Palette.lantern,
  ),
];

/// Vestíbulo del garito: cartel de neón, saldo y puertas a los juegos.
class LobbyScene extends Component with HasGameReference<BakutoGame> {
  late PixelButton _refill;
  late TextComponent _rank;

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
    add(
      PixelButton(
        label: 'LOGROS',
        size: Vector2(56, 16),
        position: Vector2(w - 132, top + 8),
        color: Palette.goldDark,
        onPressed: () => game.router.pushNamed('logros'),
      ),
    );
    add(
      _rank = TextComponent(
        textRenderer: PixelFont.body(color: Palette.greyLight),
        position: Vector2(8, top + 26),
      ),
    );

    add(NeonSign(position: Vector2(w / 2, top + 72)));

    // Nueve puestos en 3×3, cada uno con su escena animada.
    const gap = 6.0;
    final gx = ((w - 3 * GameTile.w - 2 * gap) / 2).floorToDouble();
    for (var i = 0; i < kGameDoors.length; i++) {
      final door = kGameDoors[i];
      add(
        GameTile(
          lines: door.lines,
          art: door.art,
          curtain: door.curtain,
          // Cada puesto empieza en otro punto de su animación.
          phase: i * 0.77,
          position: Vector2(
            gx + (i % 3) * (GameTile.w + gap),
            top + 118 + (i ~/ 3) * (GameTile.h + 4),
          ),
          onPressed: () => game.router.pushNamed(door.route),
        ),
      );
    }
    final y = top + 118 + 3 * (GameTile.h + 4);
    const buttonW = 190.0;
    const buttonH = 22.0;

    _refill = PixelButton(
      label: game.wallet.testing
          ? 'RECARGA DE PRUEBA +100.000'
          : 'RECARGA DIARIA',
      size: Vector2(buttonW, buttonH),
      position: Vector2((w - buttonW) / 2, y + 2),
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
    final rank = 'RANGO ${game.progress.rank.title}';
    if (_rank.text != rank) _rank.text = rank;
  }
}

/// Cartel de neón "博徒": luz fija y, de vez en cuando (cada 6-14 s), un
/// titubeo corto de uno o dos parpadeos, como un tubo viejo.
class NeonSign extends PositionComponent {
  NeonSign({super.position})
    : super(size: Vector2(132, 76), anchor: Anchor.center);

  final _kanji = PixelFont.title(color: Palette.neonPink, size: 32);
  final _kanjiDim = PixelFont.title(color: Palette.lanternDark, size: 32);
  final _sub = PixelFont.body(color: Palette.neonCyan);
  final _random = math.Random();
  double _t = 0;

  /// Cuándo empieza el próximo titubeo y sus cortes (inicio, duración).
  double _next = 4;
  List<(double, double)> _cuts = const [(0.0, 0.06)];

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _next + 0.6) {
      _next = _t + 6 + _random.nextDouble() * 8;
      final twice = _random.nextBool();
      _cuts = [
        (0.0, 0.06),
        if (twice) (0.16 + _random.nextDouble() * 0.1, 0.05),
      ];
    }
  }

  bool get _off {
    final x = _t - _next;
    if (x < 0) return false;
    return _cuts.any((c) => x >= c.$1 && x < c.$1 + c.$2);
  }

  @override
  void render(Canvas canvas) {
    final flicker = _off;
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
