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
    const lines = [
      'BAKUTO',
      'UN JUEGO DE DARKHMDDA',
      '',
      'FUENTES (SIL OPEN FONT LICENSE)',
      'SILKSCREEN - JASON KOTTKE',
      'DOTGOTHIC16 - FONTWORKS',
      '',
      'SONIDO',
      'CASINO AUDIO, INTERFACE SOUNDS,',
      'IMPACT SOUNDS, RPG AUDIO',
      '  DE KENNEY (CC0)',
      'OCULUS AUDIO PACK 01',
      '  DE OCULUS VR, LLC (CC BY 4.0)',
      'EFECTOS PROPIOS DE BAKUTO',
      '',
      'MÚSICA',
      'COMPOSICIÓN PROPIA',
      '',
      'MOTOR Y LIBRERÍAS',
      'FLUTTER (BSD-3), FLAME (MIT)',
      'CARD_TABLE_ENGINE (MIT)',
      '  DE ABDICOBOS',
      'JACKS-OR-BETTER (MIT)',
      '  DE MURBAR',
      'URL_LAUNCHER, SHARED_PREFS (BSD-3)',
      '',
      'EL RESTO: ARTE Y CÓDIGO PROPIOS',
      'LISTA COMPLETA EN CREDITS.MD',
    ];
    final panel = TextPanel(
      title: 'CRÉDITOS',
      position: Vector2(10, top + 24),
      width: w - 20,
      lines: lines,
    );
    add(panel);
    const bw = 190.0;
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(bw, 22),
        position: Vector2((w - bw) / 2, panel.position.y + panel.size.y + 12),
        onPressed: game.goBack,
      ),
    );
  }
}
