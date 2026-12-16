import 'package:flutter/foundation.dart';

import 'storage.dart';

/// Los juegos del garito, para las estadísticas.
enum GameId {
  blackjack('BLACKJACK'),
  slots('TRAGAPERRAS'),
  roulette('RULETA'),
  videoPoker('VÍDEO PÓKER'),
  scratch('RASCA Y GANA'),
  keno('KENO'),
  holdem("HOLD'EM"),
  baccarat('BACCARAT'),
  chohan('CHO-HAN');

  const GameId(this.label);

  final String label;
}

/// Lo que pasó en una ronda que se acaba de cerrar.
class RoundEvent {
  const RoundEvent(
    this.game, {
    required this.wagered,
    required this.payout,
    this.tags = const {},
  });

  final GameId game;

  /// Fichas que puso el jugador en la ronda.
  final int wagered;

  /// Fichas que recibió (apuesta incluida). 0 si perdió todo.
  final int payout;

  /// Jugadas especiales de cada juego (p. ej. `blackjack`, `pleno`).
  final Set<String> tags;

  int get net => payout - wagered;
  bool get won => net > 0;

  /// Cuántas veces lo apostado se ha cobrado (0 si no se apostó nada).
  double get multiple => wagered > 0 ? payout / wagered : 0;
}

/// Estadísticas de un juego.
class GameStats {
  const GameStats({
    this.played = 0,
    this.won = 0,
    this.wagered = 0,
    this.paid = 0,
    this.bestWin = 0,
    this.bestStreak = 0,
  });

  final int played;
  final int won;
  final int wagered;
  final int paid;

  /// Mayor ganancia neta en una ronda.
  final int bestWin;

  /// Mejor racha de rondas ganadas seguidas.
  final int bestStreak;

  /// Lo que se ha devuelto de lo apostado (el RTP que te ha salido).
  double get returned => wagered > 0 ? paid / wagered : 0;
}

/// Un logro: se desbloquea una vez y queda para siempre.
class Achievement {
  const Achievement(this.id, this.title, this.description, this.check);

  final String id;
  final String title;
  final String description;

  /// Se comprueba tras cada ronda, con el progreso ya actualizado.
  final bool Function(Progress p, RoundEvent e) check;
}

/// Rangos de bakuto según las rondas jugadas, nunca según las fichas.
class Rank {
  const Rank(this.title, this.rounds);

  final String title;

  /// Rondas jugadas (en total) a partir de las que se tiene el rango.
  final int rounds;
}

const List<Rank> kRanks = [
  Rank('NOVATO', 0),
  Rank('APRENDIZ', 25),
  Rank('HABITUAL', 100),
  Rank('TAHÚR', 300),
  Rank('BAKUTO', 1000),
  Rank('OYABUN', 3000),
];

final List<Achievement> kAchievements = [
  Achievement(
    'primera',
    'PRIMERA MANO',
    'JUEGA TU PRIMERA RONDA EN CUALQUIER MESA.',
    (p, e) => p.totalPlayed >= 1,
  ),
  Achievement(
    'cliente',
    'CLIENTE FIJO',
    'JUEGA 100 RONDAS EN TOTAL.',
    (p, e) => p.totalPlayed >= 100,
  ),
  Achievement(
    'mil',
    'MIL NOCHES',
    'JUEGA 1.000 RONDAS EN TOTAL.',
    (p, e) => p.totalPlayed >= 1000,
  ),
  Achievement(
    'ruta',
    'LA RUTA DEL GARITO',
    'JUEGA AL MENOS UNA RONDA EN LAS NUEVE MESAS.',
    (p, e) => GameId.values.every((g) => p.stats(g).played > 0),
  ),
  Achievement(
    'racha',
    'RACHA DE CINCO',
    'GANA CINCO RONDAS SEGUIDAS EN LA MISMA MESA.',
    (p, e) => p.streak(e.game) >= 5,
  ),
  Achievement(
    'diez',
    'GOLPE DE SUERTE',
    'COBRA 10 VECES LO APOSTADO EN UNA RONDA.',
    (p, e) => e.multiple >= 10,
  ),
  Achievement(
    'cien',
    'EL GORDO',
    'COBRA 100 VECES LO APOSTADO EN UNA RONDA.',
    (p, e) => e.multiple >= 100,
  ),
  Achievement(
    'diezmil',
    'NOCHE GRANDE',
    'GANA 10.000 FICHAS EN UNA SOLA RONDA.',
    (p, e) => e.net >= 10000,
  ),
  Achievement(
    'natural',
    'BLACKJACK NATURAL',
    'CONSIGUE UN BLACKJACK CON LAS DOS PRIMERAS CARTAS.',
    (p, e) => e.tags.contains('blackjack'),
  ),
  Achievement(
    'charlie',
    'CINCO CARTAS',
    'GANA AL BLACKJACK CON CINCO CARTAS SIN PASARTE.',
    (p, e) => e.tags.contains('charlie'),
  ),
  Achievement(
    'rodillos',
    'RODILLOS DE ORO',
    'COBRA 50 VECES LA APUESTA EN LA TRAGAPERRAS.',
    (p, e) => e.game == GameId.slots && e.multiple >= 50,
  ),
  Achievement(
    'pleno',
    'PLENO',
    'ACIERTA UN NÚMERO PLENO EN LA RULETA.',
    (p, e) => e.tags.contains('pleno'),
  ),
  Achievement(
    'poker',
    'PÓKER SERVIDO',
    'LIGA UN PÓKER O MÁS EN EL VÍDEO PÓKER.',
    (p, e) => e.game == GameId.videoPoker && e.multiple >= 25,
  ),
  Achievement(
    'real',
    'ESCALERA REAL',
    'LIGA LA ESCALERA REAL EN EL VÍDEO PÓKER.',
    (p, e) => e.tags.contains('real'),
  ),
  Achievement(
    'rasca',
    'BOLETO PREMIADO',
    'GANA 20 VECES EL PRECIO DE UN RASCA Y GANA.',
    (p, e) => e.game == GameId.scratch && e.multiple >= 20,
  ),
  Achievement(
    'keno',
    'BOLAS DE LA SUERTE',
    'COBRA 50 VECES LA APUESTA EN EL KENO.',
    (p, e) => e.game == GameId.keno && e.multiple >= 50,
  ),
  Achievement(
    'bote',
    'PRIMER BOTE',
    "GANA UN BOTE EN EL HOLD'EM.",
    (p, e) => e.game == GameId.holdem && e.won,
  ),
  Achievement(
    'tiburon',
    'TIBURÓN',
    "GANA 50 BOTES EN EL HOLD'EM.",
    (p, e) => p.stats(GameId.holdem).won >= 50,
  ),
  Achievement(
    'empate',
    'EMPATE PAGADO',
    'ACIERTA UN EMPATE EN EL BACCARAT.',
    (p, e) => e.tags.contains('empate'),
  ),
  Achievement(
    'cubilete',
    'OJO DE HALCÓN',
    'ACIERTA SIETE TIRADAS SEGUIDAS EN EL CHO-HAN.',
    (p, e) => e.game == GameId.chohan && p.streak(GameId.chohan) >= 7,
  ),
];

/// Estadísticas por juego, rachas, logros y rango; se guardan en el móvil.
class Progress extends ChangeNotifier {
  Progress(this._store);

  final KeyValueStore _store;

  String _k(GameId g, String field) => 'stats.${g.name}.$field';
  int _get(String key) => _store.getInt(key) ?? 0;

  GameStats stats(GameId g) => GameStats(
    played: _get(_k(g, 'played')),
    won: _get(_k(g, 'won')),
    wagered: _get(_k(g, 'wagered')),
    paid: _get(_k(g, 'paid')),
    bestWin: _get(_k(g, 'bestWin')),
    bestStreak: _get(_k(g, 'bestStreak')),
  );

  /// Racha actual de rondas ganadas en [g].
  int streak(GameId g) => _get(_k(g, 'streak'));

  int get totalPlayed =>
      GameId.values.fold(0, (t, g) => t + _get(_k(g, 'played')));

  bool unlocked(String id) => _store.getBool('achievement.$id') ?? false;

  int get unlockedCount => kAchievements.where((a) => unlocked(a.id)).length;

  Rank get rank => kRanks.lastWhere((r) => totalPlayed >= r.rounds);

  /// El rango siguiente, o `null` en el último.
  Rank? get nextRank {
    final i = kRanks.indexOf(rank);
    return i + 1 < kRanks.length ? kRanks[i + 1] : null;
  }

  /// Apunta una ronda. Devuelve los logros recién desbloqueados y, si se
  /// ha subido de rango, el nuevo.
  ({List<Achievement> achievements, Rank? rankUp}) record(RoundEvent e) {
    final before = rank;
    final g = e.game;
    void add(String field, int n) {
      if (n != 0) _store.setInt(_k(g, field), _get(_k(g, field)) + n);
    }

    add('played', 1);
    add('wagered', e.wagered);
    add('paid', e.payout);
    if (e.won) {
      add('won', 1);
      final s = streak(g) + 1;
      _store.setInt(_k(g, 'streak'), s);
      if (s > _get(_k(g, 'bestStreak'))) {
        _store.setInt(_k(g, 'bestStreak'), s);
      }
      if (e.net > _get(_k(g, 'bestWin'))) {
        _store.setInt(_k(g, 'bestWin'), e.net);
      }
    } else if (e.net < 0) {
      // Un empate (ni gana ni pierde) no corta la racha.
      _store.setInt(_k(g, 'streak'), 0);
    }

    final fresh = <Achievement>[];
    for (final a in kAchievements) {
      if (unlocked(a.id) || !a.check(this, e)) continue;
      _store.setBool('achievement.${a.id}', true);
      fresh.add(a);
    }
    final after = rank;
    notifyListeners();
    return (achievements: fresh, rankUp: after != before ? after : null);
  }
}
