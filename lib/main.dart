import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/music.dart';
import 'core/progress.dart';
import 'core/settings.dart';
import 'core/sound.dart';
import 'core/storage.dart';
import 'core/wallet.dart';
import 'game/bakuto_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final store = await PrefsStore.open();
  final settings = Settings(store);
  final sounds = KenneySoundPlayer(settings);
  sounds.preload().ignore(); // en segundo plano: no retrasa el arranque
  BackgroundMusic(settings).start().ignore();
  final game = BakutoGame(
    wallet: Wallet(store),
    settings: settings,
    sounds: sounds,
    progress: Progress(store),
  );
  runApp(BakutoApp(game: game));
}
