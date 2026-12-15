// Capturas reales del juego para el README, con datos de demostración.
// Las dibuja el propio motor de Flutter (sin Android) en build/readme/.
//
// Uso (desde la raíz del repo):
//   flutter test docs/readme/herramientas/capturas_test.dart \
//     --dart-define=BAKUTO_VERSION=demo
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

Future<void> _font(String family, String path) async {
  final l = FontLoader(family)
    ..addFont(File(path).readAsBytes().then((b) => b.buffer.asByteData()));
  await l.load();
}

typedef Shot = ({
  String name,
  String route,
  Size size,
  double dpr,
  int balance, // saldo de demostración
});

const _hd = Size(720, 1604);
const _fhd = Size(1080, 2400);
const _qhd = Size(1440, 3200);

const List<Shot> shots = [
  (name: 'aviso', route: 'disclaimer', size: _fhd, dpr: 2.625, balance: 1000),
  (name: 'vestibulo', route: 'lobby', size: _fhd, dpr: 2.625, balance: 12450),
  (name: 'recarga', route: 'lobby', size: _fhd, dpr: 2.625, balance: 640),
  (name: 'ajustes', route: 'settings', size: _fhd, dpr: 2.625, balance: 12450),
  (name: 'creditos', route: 'credits', size: _fhd, dpr: 2.625, balance: 12450),
  (name: 'hd', route: 'lobby', size: _hd, dpr: 2.0, balance: 12450),
  (name: 'fhd', route: 'lobby', size: _fhd, dpr: 2.625, balance: 12450),
  (name: 'qhd', route: 'lobby', size: _qhd, dpr: 3.5, balance: 12450),
];

void main() {
  for (final s in shots) {
    testWidgets('captura ${s.name}', (tester) async {
      await tester.runAsync(() async {
        await _font('Silkscreen', 'assets/fonts/Silkscreen-Regular.ttf');
        await _font('DotGothic16', 'assets/fonts/DotGothic16-Regular.ttf');
      });
      tester.view.physicalSize = s.size;
      tester.view.devicePixelRatio = s.dpr;

      final store = MemoryStore();
      final settings = Settings(store)
        ..disclaimerAccepted = s.route != 'disclaimer';
      final wallet = Wallet(store);
      if (s.balance > wallet.balance) {
        wallet.credit(s.balance - wallet.balance);
      } else {
        wallet.tryBet(wallet.balance - s.balance);
      }
      final game = BakutoGame(wallet: wallet, settings: settings);

      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: BakutoApp(game: game)),
      );
      // 1,2 s de animación: estrellas y farolillos en un momento "bonito".
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      if (s.route == 'settings' || s.route == 'credits') {
        game.router.pushNamed(s.route);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: s.dpr);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/readme/${s.name}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
