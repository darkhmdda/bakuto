// Capturas del baccarat (sin Android).
// Uso: flutter test tool/baccarat_shots_test.dart  ->  build/screenshots/baccarat_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/baccarat_scene.dart';
import 'package:bakuto/games/baccarat/baccarat.dart';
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

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  // nombre -> (manos previas, paso): 0 inicio, 1 apuestas, 2 repartiendo,
  // 3 resultado.
  final scenarios = <String, (int, int)>{
    'inicio': (0, 0),
    'apuestas': (0, 1),
    'repartiendo': (23, 2),
    'resultado': (23, 3),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (previous, step))
        in scenarios.entries) {
      testWidgets('baccarat $device $name', (tester) async {
        await tester.runAsync(() async {
          await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
          await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        final store = MemoryStore();
        final game = BakutoGame(
          wallet: Wallet(store, testing: true)..claimDaily(),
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
        late BaccaratScene scene;
        game.router.pushRoute(
          flame.Route(() => scene = BaccaratScene(random: Random(6))),
          name: 'baccarat_test',
        );
        await wait(6);
        if (step >= 1) {
          scene.tapSpot(BaccaratSpot.banca);
          scene.tapSpot(BaccaratSpot.banca);
          scene.tapSpot(BaccaratSpot.empate);
          for (var i = 0; i < previous; i++) {
            scene.deal();
            await wait(60);
          }
        }
        if (step >= 2) {
          scene.deal();
          await wait(step == 2 ? 28 : 60);
        }
        await wait(1);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/baccarat_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
