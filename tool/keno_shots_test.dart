// Capturas del keno (sin Android).
// Uso: flutter test tool/keno_shots_test.dart  ->  build/screenshots/keno_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/keno_scene.dart';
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
  // nombre -> paso: 0 vacío, 1 marcados, 2 sorteando, 3 resultado.
  final scenarios = <String, int>{
    'inicio': 0,
    'marcados': 1,
    'sorteando': 2,
    'resultado': 3,
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: step) in scenarios.entries) {
      testWidgets('keno $device $name', (tester) async {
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
        late KenoScene scene;
        game.router.pushRoute(
          flame.Route(() => scene = KenoScene(random: Random(12))),
          name: 'keno_test',
        );
        await wait(6);
        if (step >= 1) {
          for (final n in [7, 13, 22, 38, 41, 56, 64, 79]) {
            scene.tapNumber(n);
          }
        }
        if (step >= 2) {
          scene.press();
          await wait(step == 2 ? 26 : 60);
        }
        await wait(1);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/keno_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
