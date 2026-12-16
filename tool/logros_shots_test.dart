// Capturas de los logros (sin Android), con progreso de ejemplo.
// Uso: flutter test tool/logros_shots_test.dart  ->  build/screenshots/logros_*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/progress.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/achievements_scene.dart';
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
    '480x854': (Size(480, 854), 1.0),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final shot in ['vestibulo', 'lista', 'stats', 'aviso']) {
      testWidgets('logros $device $shot', (tester) async {
        await tester.runAsync(() async {
          await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
          await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        final store = MemoryStore();
        final progress = Progress(store);
        // Progreso de ejemplo: unas cuantas noches en el garito.
        void round(GameId g, int bet, int pay, [Set<String> tags = const {}]) =>
            progress.record(
              RoundEvent(g, wagered: bet, payout: pay, tags: tags),
            );
        for (var i = 0; i < 40; i++) {
          round(GameId.blackjack, 50, i % 3 == 0 ? 0 : 100);
          round(GameId.roulette, 20, i % 4 == 0 ? 40 : 0);
          round(GameId.slots, 10, i % 5 == 0 ? 30 : 0);
          round(GameId.chohan, 100, i % 2 == 0 ? 195 : 0);
        }
        round(GameId.blackjack, 50, 125, {'blackjack'});
        round(GameId.roulette, 10, 360, {'pleno'});
        round(GameId.keno, 20, 0);
        final game = BakutoGame(
          wallet: Wallet(store, testing: false),
          settings: Settings(store)..disclaimerAccepted = true,
          progress: progress,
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
        if (shot == 'lista' || shot == 'stats') {
          game.router.pushNamed('logros');
          await wait(10);
        }
        if (shot == 'stats') {
          final list = game.descendants().whereType<AchievementsList>().single;
          list.scroll = list.maxScroll;
          await wait(2);
        }
        if (shot == 'aviso') {
          game.recordRound(
            const RoundEvent(
              GameId.baccarat,
              wagered: 10,
              payout: 90,
              tags: {'empate'},
            ),
          );
          await wait(18);
        }
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/logros_${device}_$shot.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        await wait(80);
      });
    }
  }
}
