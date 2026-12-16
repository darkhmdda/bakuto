// Capturas de la mesa de blackjack en varias situaciones (sin Android).
// Uso: flutter test tool/blackjack_shots_test.dart  ->  build/screenshots/bj_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/blackjack_scene.dart';
import 'package:bakuto/games/blackjack/basic_strategy.dart';
import 'package:card_table_engine/card_table_engine.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadFont(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(File(path).readAsBytes().then((b) => b.buffer.asByteData()));
  await l.load();
}

/// Situaciones: cartas del sabot y qué hacer antes de la captura.
final scenarios = <String, (String, bool, void Function(BlackjackScene))>{
  'apuesta': ('', false, (_) {}),
  'consejo': ('8h 6c 8d Ks', true, (_) {}),
  'dividida': ('8h 6c 8d Ks 3c 10d', true, (s) => s.play(Jugada.dividir)),
  'seguro': ('10h Ac 9d 6s', true, (_) {}),
  'blackjack': ('Ah 9c Kd 7s', false, (_) {}),
  'pierdes': ('10h 9c 6d 7s 10s', false, (s) => s.play(Jugada.pedir)),
};

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (shoe, advice, act))
        in scenarios.entries) {
      testWidgets('bj $device $name', (tester) async {
        await tester.runAsync(() async {
          await loadFont('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
          await loadFont('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
        });
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = dpr;
        final store = MemoryStore();
        final settings = Settings(store)
          ..disclaimerAccepted = true
          ..blackjackAdvice = advice;
        final wallet = Wallet(store);
        final game = BakutoGame(wallet: wallet, settings: settings);
        final key = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: BakutoApp(game: game),
          ),
        );
        Future<void> wait(int frames) async {
          for (var i = 0; i < frames; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }

        await wait(10);
        game.router.pushNamed('blackjack');
        await wait(10);
        final scene = game.router.children
            .expand((r) => r.children)
            .whereType<BlackjackScene>()
            .first;
        if (shoe.isNotEmpty) {
          scene.session.table.useShoe(
            Deck.stacked(cards(shoe), decks: 6, random: Random(3)),
          );
          scene.startRound();
          await wait(80);
          act(scene);
          await wait(80);
        }
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/bj_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
