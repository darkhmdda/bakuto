import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/settings.dart';
import 'core/storage.dart';
import 'core/wallet.dart';
import 'game/bakuto_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final store = await PrefsStore.open();
  final game = BakutoGame(wallet: Wallet(store), settings: Settings(store));
  runApp(BakutoApp(game: game));
}
