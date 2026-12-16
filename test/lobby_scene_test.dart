import 'dart:ui';

import 'package:bakuto/app.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/sound.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/lobby_scene.dart';
import 'package:bakuto/game/ui/game_tile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('cada puesto del vestíbulo abre su mesa', (tester) async {
    // 720×1604 a dpr 2: 1,5 px lógicos por píxel del juego.
    tester.view.physicalSize = const Size(720, 1604);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final store = MemoryStore();
    final sounds = RecordingSoundPlayer();
    final game = BakutoGame(
      wallet: Wallet(store, testing: false),
      settings: Settings(store)..disclaimerAccepted = true,
      sounds: sounds,
    );
    await tester.pumpWidget(BakutoApp(game: game));
    Future<void> wait(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await wait(5);
    Offset screen(double gx, double gy) => Offset(gx * 1.5, gy * 1.5 + 0.5);
    for (final door in kGameDoors) {
      final lobby = game.router.currentRoute.children
          .whereType<LobbyScene>()
          .single;
      final tile = lobby.children.whereType<GameTile>().firstWhere(
        (t) => t.art == door.art,
      );
      final p = tile.position + tile.size / 2;
      await tester.tapAt(screen(p.x, p.y));
      await wait(4);
      expect(game.router.currentRoute.name, door.route);
      expect(sounds.played.last, Sfx.puerta);
      game.handleBack();
      await wait(8); // las persianas se abren y vuelve al vestíbulo
      expect(game.router.currentRoute.name, 'lobby');
    }
    await wait(10);
  });
}
