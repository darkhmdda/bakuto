// Capturas de la ruleta (sin Android).
// Uso: flutter test tool/roulette_shots_test.dart  ->  build/screenshots/roulette_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/roulette_scene.dart';
import 'package:bakuto/games/roulette/roulette.dart';
import 'package:flame/game.dart' as flame;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadFont(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(File(path).readAsBytes().then((b) => b.buffer.asByteData()));
  await l.load();
}

/// Apuestas de ejemplo.
const _bets = [
  'rojo',
  'pleno:17',
  'caballo:20-23',
  'cuadro:25',
  'calle:31',
  'seisena:7',
  'docena:3',
  'columna:2',
  'pleno:0',
  'trio:0-1-2',
];

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  // nombre -> (variante, fichas puestas, girar, fotogramas tras girar, info)
  final scenarios = <String, (RouletteVariant, bool, bool, int, bool)>{
    'inicio': (RouletteVariant.european, false, false, 0, false),
    'apuestas': (RouletteVariant.european, true, false, 0, false),
    'girando': (RouletteVariant.european, true, true, 30, false),
    'cae': (RouletteVariant.european, true, true, 62, false),
    'resultado': (RouletteVariant.european, true, true, 90, false),
    'tapete': (RouletteVariant.european, true, true, 130, false),
    'americana': (RouletteVariant.american, true, false, 0, false),
    'americana_res': (RouletteVariant.american, true, true, 90, false),
    'info': (RouletteVariant.european, true, true, 130, true),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (v, chips, spin, frames, info))
        in scenarios.entries) {
      testWidgets('roulette $device $name', (tester) async {
        await tester.runAsync(() async {
          await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
          await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        final store = MemoryStore();
        final game = BakutoGame(
          wallet: Wallet(store),
          settings: Settings(store)..disclaimerAccepted = true,
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: BakutoApp(game: game),
          ),
        );
        Future<void> wait(int n) async {
          for (var i = 0; i < n; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }

        await wait(10);
        late RouletteScene scene;
        game.router.pushRoute(
          flame.Route(() => scene = RouletteScene(random: Random(5))),
          name: 'roulette_test',
        );
        for (var i = 0; i < 40 && !scene.isLoaded; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await wait(1);
        }
        await wait(2);
        scene.useVariant(v);
        if (info) {
          // Unas cuantas tiradas para que haya estadísticas.
          for (var i = 0; i < 24; i++) {
            scene.table.place('rojo', 10);
            scene.table.spin();
          }
        }
        if (chips) {
          final values = [10, 50, 100, 10, 500, 50, 100, 10, 10, 50];
          for (final (i, id) in _bets.indexed) {
            scene.chip = values[i];
            if (v == RouletteVariant.american && id == 'trio:0-1-2') {
              scene.bet('caballo:0-00');
            } else {
              scene.bet(id);
            }
          }
          scene.chip = 10;
        }
        await wait(40); // se apaga el nombre de la última apuesta
        if (spin) {
          scene.spin();
          await wait(frames);
        }
        if (info) scene.stats.visible = true;
        await wait(1);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/roulette_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
