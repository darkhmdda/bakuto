import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:card_table_engine/card_table_engine.dart' show PlayingCard;

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/baccarat/baccarat.dart';
import '../bakuto_game.dart';
import '../ui/bet_selector.dart';
import '../ui/card_art.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

enum BaccaratPhase { apostando, repartiendo, fin }

/// Baccarat (punto banco): se apuesta a jugador, empate o banca y se reparte.
/// Las cartas salen solas, con la regla de la tercera carta.
class BaccaratScene extends Component with HasGameReference<BakutoGame> {
  BaccaratScene({this.random});

  final math.Random? random;

  late final BaccaratSession session = BaccaratSession(
    game.wallet,
    random: random,
  );

  /// Segundos entre carta y carta.
  static const double cardTime = 0.45;

  BaccaratPhase phase = BaccaratPhase.apostando;
  BaccaratRound? round;

  /// Cartas de [round] ya destapadas, en orden de reparto.
  int shownCards = 0;
  String message = 'TOCA UNA CASILLA PARA APOSTAR';

  late double top;
  late double x0;
  late final ChipCounter counter;
  late final BetSelector chips;
  late final PixelButton _main;
  late final PixelButton _clear;
  double _phaseTime = 0;
  double _t = 0;

  double get time => _t;

  bool get canBet => phase != BaccaratPhase.repartiendo;

  /// Resultado a la vista (todas las cartas destapadas).
  bool get revealed => phase == BaccaratPhase.fin && round != null;

  @override
  Future<void> onLoad() async {
    top = game.safeTop;
    x0 = ((game.size.x - kBaseWidth) / 2).floorToDouble();

    add(_Table(this));
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(52, 16),
        position: Vector2(x0 + 4, top + 6),
        color: Palette.wood,
        onPressed: () => game.goBack(),
      ),
    );
    counter = ChipCounter(position: Vector2(x0 + 140, top + 6));
    add(counter);
    for (final s in BaccaratSpot.values) {
      add(_SpotArea(this, s));
    }
    _clear = PixelButton(
      label: 'BORRAR',
      size: Vector2(76, 18),
      position: Vector2(x0 + 4, top + 362),
      color: Palette.wood,
      sound: Sfx.chipsCollide,
      onPressed: clear,
    );
    add(_clear);
    chips = BetSelector(
      steps: BaccaratSession.chips,
      label: 'FICHA',
      position: Vector2(x0 + 4, top + 392),
    );
    add(chips);
    _main = PixelButton(
      label: 'REPARTIR',
      size: Vector2(232, 24),
      position: Vector2(x0 + 4, top + 420),
      sound: null,
      onPressed: deal,
    );
    add(_main);
  }

  /// Pone una ficha del valor elegido en [spot].
  void tapSpot(BaccaratSpot spot) {
    if (!canBet) return;
    if (session.place(spot, chips.value)) {
      game.sounds.play(Sfx.chipsHandle, volume: 0.7);
      message = '';
    } else {
      message = 'NO TE LLEGA PARA MÁS FICHAS';
    }
  }

  void clear() {
    if (!canBet) return;
    session.clear();
    message = 'TOCA UNA CASILLA PARA APOSTAR';
  }

  void deal() {
    if (!canBet) return;
    final r = session.deal();
    if (r == null) {
      message = session.staked == 0
          ? 'PRIMERO APUESTA'
          : 'NO TE LLEGA PARA ESA APUESTA';
      return;
    }
    round = r;
    counter.hidden = r.payout;
    shownCards = 0;
    phase = BaccaratPhase.repartiendo;
    _phaseTime = 0;
    message = '';
    game.sounds.play(
      session.shuffled ? Sfx.cardShuffle : Sfx.cardShove,
      volume: 0.6,
    );
  }

  @override
  void update(double dt) {
    _t += dt;
    _phaseTime += dt;
    final r = round;
    if (phase == BaccaratPhase.repartiendo && r != null) {
      final n = r.coup.dealOrder.length;
      final due = math.min(n, (_phaseTime / cardTime).floor());
      if (due > shownCards) {
        shownCards = due;
        game.sounds.play(Sfx.repartir, volume: 0.8);
      }
      if (_phaseTime >= (n + 0.6) * cardTime) {
        phase = BaccaratPhase.fin;
        _finish(r);
      }
    }
    _main.enabled = canBet && session.staked > 0;
    _main.label = phase == BaccaratPhase.repartiendo
        ? 'REPARTIENDO...'
        : (round == null ? 'REPARTIR' : 'REPARTIR OTRA');
    _clear.enabled = canBet && session.staked > 0;
    chips.enabled = canBet;
  }

  void _finish(BaccaratRound r) {
    game.recordRound(
      RoundEvent(
        GameId.baccarat,
        wagered: r.staked,
        payout: r.payout,
        tags: {
          if (r.coup.winner == BaccaratSpot.empate &&
              (r.stakes[BaccaratSpot.empate] ?? 0) > 0)
            'empate',
        },
      ),
    );
    if (counter.hidden > 0) {
      counter.hidden = 0;
      game.celebrate(r.payout, r.staked);
    }
  }
}

/// Casilla de apuesta: JUGADOR, EMPATE o BANCA.
class _SpotArea extends PositionComponent
    with TapCallbacks, HasGameReference<BakutoGame> {
  _SpotArea(this.s, this.spot) : super(priority: 1);

  final BaccaratScene s;
  final BaccaratSpot spot;

  final _label = PixelFont.body();
  final _labelDark = PixelFont.body(color: Palette.ink);
  final _pays = PixelFont.body(color: Palette.greyLight);
  final _bet = PixelFont.body(color: Palette.ink);

  static Color colorOf(BaccaratSpot s) => switch (s) {
    BaccaratSpot.jugador => Palette.neonCyan,
    BaccaratSpot.empate => Palette.gold,
    BaccaratSpot.banca => Palette.lantern,
  };

  @override
  Future<void> onLoad() async {
    position = Vector2(s.x0 + 4 + spot.index * 79.0, s.top + 274);
    size = Vector2(74, 82);
  }

  @override
  void onTapDown(TapDownEvent event) => s.tapSpot(spot);

  @override
  void render(Canvas c) {
    final winner = s.revealed && s.round!.coup.winner == spot;
    final blink = (s.time * 3).floor().isEven;
    final col = colorOf(spot);
    Px.rect(c, 0, 0, size.x, size.y, winner && blink ? Palette.goldLight : col);
    Px.rect(c, 1, 1, size.x - 2, size.y - 2, Palette.ink);
    Px.rect(c, 2, 2, size.x - 4, size.y - 4, Palette.feltDark);
    Px.rect(c, 2, 2, size.x - 4, 14, col);
    (spot == BaccaratSpot.banca ? _label : _labelDark).render(
      c,
      spot.label,
      Vector2(size.x / 2, 9),
      anchor: Anchor.center,
    );
    _pays.render(c, spot.pays, Vector2(size.x / 2, 26), anchor: Anchor.center);

    final stake = s.session.stakes[spot]!;
    if (stake > 0) {
      // Montón de fichas: una más por cada ficha mínima, hasta 5.
      final n = math.min(5, 1 + stake ~/ 200);
      for (var i = 0; i < n; i++) {
        Px.coin(c, size.x / 2 - 3, 50 - i * 3.0);
      }
      Px.box(c, 6, 64, size.x - 12, 13, fill: Palette.gold);
      _bet.render(
        c,
        formatChips(stake),
        Vector2(size.x / 2, 71),
        anchor: Anchor.center,
      );
    }
  }
}

/// Tapete, cartas, totales, mensaje e historial (bead plate).
class _Table extends Component with HasGameReference<BakutoGame> {
  _Table(this.s) : super(priority: -10);

  final BaccaratScene s;
  final _cyan = PixelFont.body(color: Palette.neonCyan);
  final _red = PixelFont.body(color: Palette.lanternGlow);
  final _text = PixelFont.body();
  final _dim = PixelFont.body(color: Palette.grey);
  final _feltText = PixelFont.body(color: Palette.felt);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _total = PixelFont.title(color: Palette.goldLight);

  @override
  void render(Canvas c) {
    final w = game.size.x;
    final top = s.top;
    final x0 = s.x0;
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);
    Px.rect(c, 0, top + 26, w, 362, Palette.wood);
    Px.rect(c, 0, top + 28, w, 358, Palette.felt);

    final r = s.round;
    final shown = r == null
        ? const <(BaccaratSpot, PlayingCard)>[]
        : r.coup.dealOrder.take(s.shownCards).toList();
    _hand(c, BaccaratSpot.banca, top + 34, shown, r);
    _hand(c, BaccaratSpot.jugador, top + 124, shown, r);

    // Mensaje o resultado.
    final my = top + 206;
    if (s.revealed && r != null) {
      final coup = r.coup;
      final text = switch (coup.winner) {
        BaccaratSpot.banca =>
          'GANA LA BANCA, ${coup.bankerTotal} A ${coup.playerTotal}',
        BaccaratSpot.jugador =>
          'GANA EL JUGADOR, ${coup.playerTotal} A ${coup.bankerTotal}',
        BaccaratSpot.empate => 'EMPATE A ${coup.playerTotal}',
      };
      _text.render(c, text, Vector2(w / 2, my), anchor: Anchor.center);
      final net = r.net;
      final line = net > 0
          ? 'GANAS ${formatChips(net)}'
          : (net < 0
                ? 'PIERDES ${formatChips(-net)}'
                : 'RECUPERAS LO APOSTADO');
      (net > 0 ? _gold : (net < 0 ? _red : _text)).render(
        c,
        line,
        Vector2(w / 2, my + 12),
        anchor: Anchor.center,
      );
    } else {
      _text.render(c, s.message, Vector2(w / 2, my + 6), anchor: Anchor.center);
    }

    // Bead plate: 6 filas, de arriba abajo y de izquierda a derecha.
    final bx = x0 + 14;
    final by = top + 226;
    Px.rect(c, bx - 2, by - 2, 30 * 7 + 3, 6 * 7 + 3, Palette.feltDark);
    final hist = s.session.history;
    final count = s.revealed || s.phase == BaccaratPhase.apostando
        ? hist.length
        : math.max(0, hist.length - 1);
    for (var i = 0; i < count; i++) {
      final col = i ~/ 6;
      final row = i % 6;
      Px.disc(
        c,
        bx + col * 7 + 3,
        by + row * 7 + 3,
        3,
        _SpotArea.colorOf(hist[i]),
      );
    }
    if (count == 0) {
      _feltText.render(
        c,
        'HISTORIAL',
        Vector2(bx + 105, by + 20),
        anchor: Anchor.center,
      );
    }

    // Sabot.
    _dim.render(
      c,
      'SABOT: ${s.session.cardsLeft} CARTAS',
      Vector2(x0 + 236, top + 371),
      anchor: Anchor.centerRight,
    );

    _dim.render(
      c,
      'RTP BANCA 98,9 % · JUGADOR 98,8 %',
      Vector2(w / 2, top + 456),
      anchor: Anchor.center,
    );
    _dim.render(
      c,
      'EMPATE 85,6 % · SIN DINERO REAL',
      Vector2(w / 2, top + 468),
      anchor: Anchor.center,
    );
  }

  /// Fila de una mano: nombre, cartas destapadas y total.
  void _hand(
    Canvas c,
    BaccaratSpot who,
    double y,
    List<(BaccaratSpot, PlayingCard)> shown,
    BaccaratRound? r,
  ) {
    final x0 = s.x0;
    final isBank = who == BaccaratSpot.banca;
    (isBank ? _red : _cyan).render(
      c,
      isBank ? 'BANCA' : 'JUGADOR',
      Vector2(x0 + 8, y + 4),
      anchor: Anchor.centerLeft,
    );
    final mine = [
      for (final (spot, card) in shown)
        if (spot == who) card,
    ];
    for (var i = 0; i < 3; i++) {
      final cx = x0 + 8 + i * 48.0;
      final cy = y + 12;
      if (i < mine.length) {
        CardArt.drawBig(c, mine[i], cx, cy, faceUp: true);
      } else if (i < 2) {
        Px.rect(c, cx, cy, CardArt.bigW, CardArt.bigH, Palette.feltDark);
      }
    }
    // Total.
    final tx = x0 + 160;
    Px.box(
      c,
      tx + 12,
      y + 22,
      52,
      40,
      fill: Palette.feltDark,
      border: Palette.ink,
    );
    _dim.render(c, 'PUNTOS', Vector2(tx + 38, y + 30), anchor: Anchor.center);
    if (mine.isNotEmpty) {
      _total.render(
        c,
        '${Baccarat.total(mine)}',
        Vector2(tx + 38, y + 47),
        anchor: Anchor.center,
      );
    }
    if (s.revealed && r != null && r.coup.winner == who) {
      Px.rect(c, tx + 12, y + 62, 52, 2, Palette.gold);
    }
  }
}
