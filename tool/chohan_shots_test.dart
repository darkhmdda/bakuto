// Capturas del chō-han (sin Android).
// Uso: flutter test tool/chohan_shots_test.dart  ->  build/screenshots/chohan_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/ui/pixel_button.dart';
import 'package:bakuto/game/scenes/chohan_scene.dart';
import 'package:bakuto/games/chohan/chohan.dart';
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

/// Rondas previas para llenar el historial; la última se apuesta a CHO.
const previous = 9;

ChohanSide sideFor(int i) => ChohanSide.values[i % 2];

/// Semilla con la que la ronda final (a CHO) sale [win].
int seedFor({required bool win}) {
  for (var seed = 0; ; seed++) {
    final w = Wallet(MemoryStore(), testing: true)..claimDaily();
    final g = ChohanGame(w, random: Random(seed));
    for (var i = 0; i < previous; i++) {
      g.shake();
      g.bet(sideFor(i), 20);
    }
    g.shake();
    if (g.bet(ChohanSide.cho, 100)!.won == win) return seed;
  }
}

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  final win = seedFor(win: true);
  final lose = seedFor(win: false);
  // nombre -> (semilla, paso): 0 inicio, 1 agitando, 2 apostando, 3 resultado.
  final scenarios = <String, (int, int)>{
    'inicio': (0, 0),
    'agitando': (win, 1),
    'apostando': (win, 2),
    'gana': (win, 3),
    'pierde': (lose, 3),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (seed, step)) in scenarios.entries) {
      testWidgets('chohan $device $name', (tester) async {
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
        late ChohanScene scene;
        game.router.pushRoute(
          flame.Route(() => scene = ChohanScene(random: Random(seed))),
          name: 'chohan_test',
        );
        await wait(6);
        if (step >= 1) {
          for (var i = 0; i < previous; i++) {
            scene.press();
            await wait(20);
            scene.choose(sideFor(i));
            scene.press();
            await wait(12);
          }
          // Apuesta de 100 en la ronda final.
          while (scene.bets.value < 100) {
            scene.bets.children.whereType<PixelButton>().last.onPressed();
          }
          scene.press();
          await wait(step == 1 ? 8 : 20);
        }
        if (step >= 2) scene.choose(ChohanSide.cho);
        if (step == 3) {
          scene.press();
          await wait(12);
        }
        await wait(1);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/chohan_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
