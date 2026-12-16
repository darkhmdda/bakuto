import 'package:bakuto/app.dart';
import 'package:bakuto/core/changelog.dart';
import 'package:bakuto/core/settings.dart';
import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/game/bakuto_game.dart';
import 'package:bakuto/game/scenes/about_scene.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Acerca de: abre la nota más nueva y despliega las demás', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1604);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = MemoryStore();
    final game = BakutoGame(
      wallet: Wallet(store),
      settings: Settings(store)..disclaimerAccepted = true,
    );
    await tester.pumpWidget(BakutoApp(game: game));
    await tester.pump(const Duration(milliseconds: 100));
    game.router.pushNamed('about');
    // La carga del icono es asíncrona de verdad (lee el asset).
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    final list = game.router.children
        .expand((r) => r.descendants())
        .whereType<AboutList>()
        .single;
    expect(list.expanded, {kChangelog.first.version});
    final closed = list.contentHeight;
    list.expanded.addAll(kChangelog.map((n) => n.version));
    expect(list.contentHeight, greaterThan(closed));
    expect(list.maxScroll, greaterThan(0));
  });
}
