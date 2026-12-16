import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'core/pixel.dart';
import 'game/bakuto_game.dart';

/// Coloca el lienzo pixel con escalado **entero** sobre píxeles físicos,
/// centrado, con bandas del color de la noche alrededor.
class PixelViewport extends StatefulWidget {
  const PixelViewport({super.key, required this.game});

  final BakutoGame game;

  @override
  State<PixelViewport> createState() => _PixelViewportState();
}

class _PixelViewportState extends State<PixelViewport> {
  // El tamaño del lienzo se fija la primera vez: las escenas se construyen
  // con él y no se recolocan. Si luego cambia la pantalla, solo se reescala.
  (int, int)? _canvas;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ColoredBox(
      color: Palette.night,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = PixelLayout.fit(
            constraints.maxWidth * dpr,
            constraints.maxHeight * dpr,
          );
          final (width, height) = _canvas ??= (layout.width, layout.height);
          // Tamaño en píxeles lógicos de Flutter que equivale a
          // `layout.scale` píxeles físicos por píxel del juego.
          final logicalScale = layout.scale / dpr;
          widget.game.pixelScale = layout.scale;
          return Center(
            child: SizedBox(
              width: width * logicalScale,
              height: height * logicalScale,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: width.toDouble(),
                  height: height.toDouble(),
                  child: GameWidget(game: widget.game),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class BakutoApp extends StatelessWidget {
  const BakutoApp({super.key, required this.game});

  final BakutoGame game;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Bakuto',
      color: Palette.night,
      debugShowCheckedModeBanner: false,
      onGenerateRoute: (settings) => PageRouteBuilder<void>(
        settings: settings,
        pageBuilder: (context, _, _) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            // "Atrás" vuelve a la escena anterior; en el vestíbulo cierra la app.
            if (!game.handleBack()) SystemNavigator.pop();
          },
          child: PixelViewport(game: game),
        ),
      ),
    );
  }
}
