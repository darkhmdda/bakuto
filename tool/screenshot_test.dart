// Capturas de las escenas a 1080×2400 (sin Android).
// Uso: flutter test tool/screenshot_test.dart  ->  build/screenshots/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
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
  for (final route in ['disclaimer', 'lobby', 'settings', 'credits']) {
    testWidgets('shot $route', (tester) async {
      await tester.runAsync(() async {
        await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
        await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
      });
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      final store = MemoryStore();
      final settings = Settings(store)
        ..disclaimerAccepted = route != 'disclaimer';
      final wallet = Wallet(store)..tryBet(350);
      final game = BakutoGame(wallet: wallet, settings: settings);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: BakutoApp(game: game),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (route == 'settings' || route == 'credits') {
        game.router.pushNamed(route);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2.625);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        (File('build/screenshots/$route.png')..createSync(recursive: true))
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
