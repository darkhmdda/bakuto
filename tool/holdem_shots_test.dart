// Capturas del Texas Hold'em (sin Android).
// Uso: flutter test tool/holdem_shots_test.dart  ->  build/screenshots/holdem_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/holdem_scene.dart';
import 'package:bakuto/games/holdem/holdem_session.dart';
import 'package:card_table_engine/card_table_engine.dart';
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
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    testWidgets('holdem $device', (tester) async {
      await tester.runAsync(() async {
        await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
        await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      final store = MemoryStore();
      final game = BakutoGame(
        wallet: Wallet(store),
        settings: Settings(store)
          ..disclaimerAccepted = true
          ..holdemCalc = true,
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

      Future<void> shot(String name) async {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/holdem_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }

      await wait(10);
      late HoldemScene scene;
      game.router.pushRoute(
        flame.Route(
          () => scene = HoldemScene(
            random: Random(8),
            thinker: (sit, p, seed) async =>
                PokerBotBrain(random: Random(seed)).decide(sit, p),
            equity: (hole, board, opp) async =>
                PokerBotBrain(random: Random(1))
                    .estimateEquity(hole, board, opp, iterations: 400),
          ),
        ),
        name: 'holdem_shots',
      );
      await wait(6);
      await shot('mesas');
      scene.sit(HoldemStakes.baja);

      final taken = <String>{};
      for (var hand = 0; hand < 40 && taken.length < 5; hand++) {
        var guard = 0;
        while (!scene.handFinished && guard++ < 2000) {
          final s = scene.session!;
          if (scene.canAct) {
            await wait(1);
            if (!taken.contains('preflop') && scene.shownBoard == 0) {
              taken.add('preflop');
              await shot('preflop');
            } else if (!taken.contains('flop') &&
                scene.shownBoard >= 3 &&
                scene.winChance != null) {
              scene.preset(0.5);
              await wait(1);
              taken.add('flop');
              await shot('flop');
            }
            scene.pressCall();
          } else if (!taken.contains('showdown') &&
              s.table.outcome != null &&
              !s.table.outcome!.byFold &&
              scene.shownHands.length == 1 &&
              s.table.outcome!.hands.length >= 3) {
            taken.add('showdown');
            await shot('showdown');
          }
          await wait(1);
        }
        final out = scene.session!.table.outcome!;
        if (!taken.contains('final') && !out.byFold && out.hands.length >= 3) {
          await wait(2);
          taken.add('final');
          await shot('final');
        }
        if (!taken.contains('pensando')) {
          // Un bot pensando a media mano.
        }
        scene.nextHand();
        await wait(2);
      }
    });
  }
}
