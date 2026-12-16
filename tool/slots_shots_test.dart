// Capturas de la tragaperras (sin Android).
// Uso: flutter test tool/slots_shots_test.dart  ->  build/screenshots/slots_*.png
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/slots_scene.dart';
import 'package:bakuto/games/slots/slot_machine.dart';
import 'package:bakuto/games/slots/video_slot.dart';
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

/// Semilla con la que la primera tirada da el premio pedido (o ninguno).
int seedFor(bool Function(SpinResult) ok) {
  for (var seed = 0; ; seed++) {
    final m = SlotMachine(Wallet(MemoryStore()), random: Random(seed));
    if (ok(m.spin(10)!)) return seed;
  }
}

/// Igual, para la máquina de 5 rodillos (apuesta de 2 por línea).
int videoSeedFor(bool Function(VideoSpinResult) ok) {
  for (var seed = 0; ; seed++) {
    final m = VideoSlotMachine(Wallet(MemoryStore()), random: Random(seed));
    if (ok(m.spin(2)!)) return seed;
  }
}

void main() {
  const devices = {
    '720x1604': (Size(720, 1604), 2.0),
    '1080x2400': (Size(1080, 2400), 2.625),
  };
  final scenarios = <String, (int?, int, bool)>{
    'inicio': (null, 0, false),
    'girando': (seedFor((r) => r.win == 0), 12, false),
    'premio': (seedFor((r) => r.pay?.multiplier == 20), 80, false),
    'sin_premio': (seedFor((r) => r.win == 0), 80, false),
    '5_inicio': (null, 0, true),
    '5_premio': (videoSeedFor((r) => r.wins.length >= 2), 90, true),
    '5_v': (videoSeedFor((r) => r.wins.any((w) => w.line >= 3)), 90, true),
  };
  for (final MapEntry(key: device, value: (size, dpr)) in devices.entries) {
    for (final MapEntry(key: name, value: (seed, frames, five))
        in scenarios.entries) {
      testWidgets('slots $device $name', (tester) async {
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
        game.router.pushRoute(
          flame.Route(
            () => SlotsScene(random: Random(seed ?? 0), fiveReels: five),
          ),
          name: 'slots_test',
        );
        await wait(10);
        if (seed != null) {
          game.router.children
              .expand((r) => r.children)
              .whereType<SlotsScene>()
              .single
              .spin();
          await wait(frames);
        }
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await boundary.toImage(pixelRatio: dpr);
          final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
          (File('build/screenshots/slots_${device}_$name.png')
                ..createSync(recursive: true))
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      });
    }
  }
}
