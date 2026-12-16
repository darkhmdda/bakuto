import 'package:bakuto/core/progress.dart';
import 'package:bakuto/core/storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  RoundEvent win(
    GameId g,
    int bet,
    int payout, [
    Set<String> tags = const {},
  ]) => RoundEvent(g, wagered: bet, payout: payout, tags: tags);

  test('estadísticas por juego y rachas', () {
    final p = Progress(MemoryStore());
    p.record(win(GameId.blackjack, 10, 20));
    p.record(win(GameId.blackjack, 10, 20));
    p.record(win(GameId.blackjack, 10, 10)); // empate: no corta la racha
    expect(p.streak(GameId.blackjack), 2);
    p.record(win(GameId.blackjack, 10, 0));
    expect(p.streak(GameId.blackjack), 0);
    final s = p.stats(GameId.blackjack);
    expect(s.played, 4);
    expect(s.won, 2);
    expect(s.wagered, 40);
    expect(s.paid, 50);
    expect(s.bestWin, 10);
    expect(s.bestStreak, 2);
    expect(s.returned, closeTo(1.25, 1e-9));
    expect(p.stats(GameId.keno).played, 0);
  });

  test('los logros se desbloquean una sola vez y se guardan', () {
    final store = MemoryStore();
    final p = Progress(store);
    var r = p.record(win(GameId.roulette, 10, 360, {'pleno'}));
    expect(
      r.achievements.map((a) => a.id),
      containsAll(['primera', 'pleno', 'diez']),
    );
    r = p.record(win(GameId.roulette, 10, 360, {'pleno'}));
    expect(r.achievements, isEmpty);
    // Otro Progress sobre el mismo almacén los recuerda.
    expect(Progress(store).unlocked('pleno'), isTrue);
    expect(Progress(store).unlockedCount, 3);
  });

  test('la ruta del garito pide jugar en las nueve mesas', () {
    final p = Progress(MemoryStore());
    for (final g in GameId.values.skip(1)) {
      p.record(win(g, 10, 0));
    }
    expect(p.unlocked('ruta'), isFalse);
    final r = p.record(win(GameId.values.first, 10, 0));
    expect(r.achievements.map((a) => a.id), contains('ruta'));
  });

  test('el rango depende de las rondas jugadas, no de las fichas', () {
    final p = Progress(MemoryStore());
    expect(p.rank.title, 'NOVATO');
    ({List<Achievement> achievements, Rank? rankUp}) last = (
      achievements: const [],
      rankUp: null,
    );
    for (var i = 0; i < 25; i++) {
      last = p.record(win(GameId.keno, 10, 0)); // pierde siempre
    }
    expect(last.rankUp?.title, 'APRENDIZ');
    expect(p.rank.title, 'APRENDIZ');
    expect(p.nextRank?.title, 'HABITUAL');
  });

  test('cada logro tiene un id único y textos cortos en mayúsculas', () {
    final ids = kAchievements.map((a) => a.id).toSet();
    expect(ids.length, kAchievements.length);
    for (final a in kAchievements) {
      expect(a.title, a.title.toUpperCase());
      expect(a.description, a.description.toUpperCase());
      expect(a.title.length, lessThanOrEqualTo(20), reason: a.title);
    }
  });
}
