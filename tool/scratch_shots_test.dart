// Capturas del rasca y gana (sin Android).
// Uso: flutter test tool/scratch_shots_test.dart  ->  build/screenshots/rasca_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/scratch_scene.dart';
import 'package:bakuto/games/scratch/scratch_card.dart';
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

int seedFor(bool Function(ScratchTicket) ok) {
  for (var seed = 0; ; seed++) {
    if (ok(ScratchGame(Wallet(MemoryStore()), random: Random(seed)).draw(10))) {
      return seed;
    }
  }
}

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  final win = seedFor((t) => (t.prize?.multiplier ?? 0) >= 5);
  final lose = seedFor((t) => t.prize == null);
  // nombre -> (semilla, paso): 0 inicio, 1 comprado, 2 a medias, 3 terminado.
  final scenarios = <String, (int, int)>{
    'inicio': (0, 0),
    'comprado': (win, 1),
    'a_medias': (win, 2),
    'premio': (win, 3),
    'sin_premio': (lose, 3),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (seed, step)) in scenarios.entries) {
      testWidgets('rasca $device $name', (tester) async {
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
        late ScratchScene scene;
        game.router.pushRoute(
          flame.Route(() => scene = ScratchScene(random: Random(seed))),
          name: 'rasca_test',
        );
        await wait(6);
        if (step >= 1) scene.press();
        if (step == 2) {
          // Unos trazos en zigzag, como un dedo.
          final x = scene.areaX, y = scene.areaY;
          var p = ui.Offset(x + 6, y + 10);
          for (var k = 0; k < 14; k++) {
            final q = ui.Offset(
              x + (k.isEven ? 150.0 : 10.0),
              y + 14 + k * 7.0,
            );
            scene.scratchLine(p, q);
            p = q;
          }
        }
        if (step == 3) scene.press();
        await wait(step == 3 ? 3 : 1);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/rasca_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
