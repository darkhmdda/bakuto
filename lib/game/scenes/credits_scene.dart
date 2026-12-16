import 'package:flame/components.dart';

import '../bakuto_game.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import 'text_panel.dart';

/// Créditos y licencias. Mantener sincronizado con CREDITS.md.
class CreditsScene extends Component with HasGameReference<BakutoGame> {
  @override
  Future<void> onLoad() async {
    final top = game.safeTop;
    final w = game.size.x;

    add(NightBackdrop(lanterns: false));
    add(
      TextPanel(
        title: 'CRÉDITOS',
        position: Vector2(10, top + 40),
        size: Vector2(w - 20, 260),
        lines: const [
          'BAKUTO',
          'UN JUEGO DE DARKHMDDA',
          '',
          'FUENTES',
          'SILKSCREEN - JASON KOTTKE',
          '  SIL OPEN FONT LICENSE 1.1',
          'DOTGOTHIC16 - FONTWORKS',
          '  SIL OPEN FONT LICENSE 1.1',
          '',
          'SONIDO: CASINO AUDIO - KENNEY',
          '  CC0 (DOMINIO PÚBLICO)',
          '',
          'MOTOR',
          'FLUTTER (BSD-3) Y FLAME (MIT)',
          'CARD_TABLE_ENGINE - ABDICOBOS',
          '  MIT',
          '',
          'ARTE PIXEL Y CÓDIGO: PROPIOS',
          'LISTA COMPLETA EN CREDITS.MD',
        ],
      ),
    );
    const bw = 190.0;
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(bw, 22),
        position: Vector2((w - bw) / 2, top + 320),
        onPressed: game.router.pop,
      ),
    );
  }
}
