// Capturas del vídeo póker (sin Android).
// Uso: flutter test tool/video_poker_shots_test.dart  ->  build/screenshots/vp_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/video_poker_scene.dart';
import 'package:bakuto/games/video_poker/jacks_or_better.dart';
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

/// Semilla cuya primera mano, jugada con el mejor descarte, da [ok].
int seedFor(bool Function(PokerHand) ok) {
  for (var seed = 0; ; seed++) {
    final s = VideoPokerSession(Wallet(MemoryStore()), random: Random(seed));
    s.deal(10);
    s.hold(analyzeHand(s.hand).recommended);
    s.draw();
    if (ok(s.result)) return seed;
  }
}

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  final winSeed = seedFor((h) => h.index >= PokerHand.doblePareja.index);
  // nombre -> (semilla, entrenador, paso)
  // paso: 0 inicio, 1 repartida con 2 guardadas, 2 entrenador avisa,
  // 3 resultado con el mejor descarte.
  final scenarios = <String, (int, bool, int)>{
    'inicio': (0, false, 0),
    'descarte': (3, false, 1),
    'entrenador': (3, true, 2),
    'premio': (winSeed, true, 3),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (seed, trainer, step))
        in scenarios.entries) {
      testWidgets('vp $device $name', (tester) async {
        await tester.runAsync(() async {
          await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
          await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        final store = MemoryStore();
        final settings = Settings(store)
          ..disclaimerAccepted = true
          ..pokerTrainer = trainer;
        final game = BakutoGame(wallet: Wallet(store), settings: settings);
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
        late VideoPokerScene scene;
        game.router.pushRoute(
          flame.Route(
            () => scene = VideoPokerScene(
              random: Random(seed),
              analyzer: (h) async => analyzeHand(h),
            ),
          ),
          name: 'vp_test',
        );
        await wait(6);
        if (step >= 1) {
          scene.press();
          await wait(20);
          final a = analyzeHand(scene.session.hand);
          if (step == 3) {
            scene.session.hold(a.recommended);
            scene.press();
            await wait(25);
          } else {
            // Guarda dos cartas que no son el mejor descarte.
            var mask = 3;
            if (a.isOptimal(mask)) mask = 5;
            scene.session.hold(mask);
            if (step == 2) scene.press();
            await wait(2);
          }
        }
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/vp_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
