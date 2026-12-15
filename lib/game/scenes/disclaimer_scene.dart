import 'package:flame/components.dart';
import 'package:flutter/services.dart';

import '../../core/pixel.dart';
import '../bakuto_game.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import 'text_panel.dart';

/// Aviso obligatorio la primera vez: juego simulado, sin dinero real, +18.
class DisclaimerScene extends Component with HasGameReference<BakutoGame> {
  @override
  Future<void> onLoad() async {
    final top = game.safeTop;
    final w = game.size.x;
    final accepted = game.settings.disclaimerAccepted;

    add(NightBackdrop(lanterns: false));
    add(
      TextPanel(
        title: '注意 · AVISO',
        position: Vector2(10, top + 60),
        size: Vector2(w - 20, 230),
        lines: const [
          'BAKUTO ES UN JUEGO DE CASINO',
          'SIMULADO, SOLO PARA ENTRETENERSE.',
          '',
          'LAS FICHAS SON VIRTUALES:',
          'NO SE COMPRAN, NO SE VENDEN',
          'Y NO SE CANJEAN POR DINERO',
          'NI POR NINGÚN PREMIO.',
          '',
          'GANAR AQUÍ NO SIGNIFICA QUE',
          'VAYAS A GANAR EN UN CASINO REAL.',
          '',
          'SOLO PARA MAYORES DE 18 AÑOS.',
          'SI EL JUEGO TE CAUSA PROBLEMAS,',
          'PIDE AYUDA.',
        ],
      ),
    );

    const bw = 190.0;
    if (accepted) {
      add(
        PixelButton(
          label: 'VOLVER',
          size: Vector2(bw, 22),
          position: Vector2((w - bw) / 2, top + 310),
          onPressed: game.router.pop,
        ),
      );
      return;
    }

    add(
      PixelButton(
        label: 'TENGO +18 · ENTRAR',
        size: Vector2(bw, 22),
        position: Vector2((w - bw) / 2, top + 310),
        onPressed: () {
          game.settings.disclaimerAccepted = true;
          game.router.pushReplacementNamed('lobby');
        },
      ),
    );
    add(
      PixelButton(
        label: 'SALIR',
        size: Vector2(bw, 22),
        position: Vector2((w - bw) / 2, top + 340),
        color: Palette.wood,
        onPressed: SystemNavigator.pop,
      ),
    );
  }
}
