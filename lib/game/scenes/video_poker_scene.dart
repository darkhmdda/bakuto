import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui';

import 'package:card_table_engine/card_table_engine.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/services.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../../core/sound.dart';
import '../../games/video_poker/jacks_or_better.dart';
import '../bakuto_game.dart';
import '../ui/bet_selector.dart';
import '../ui/card_art.dart';
import '../ui/chip_counter.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

/// Calcula el mejor descarte. En la app va en otro isolate (son ~2,6 millones
/// de manos); los tests pueden pasar uno directo.
typedef PokerAnalyzer = Future<HandAnalysis> Function(List<int> hand);

Future<HandAnalysis> _isolateAnalyzer(List<int> hand) {
  final h = List<int>.of(hand);
  return Isolate.run(() => analyzeHand(h));
}

/// Vídeo póker Jacks or Better 9/6 con modo entrenador.
class VideoPokerScene extends Component with HasGameReference<BakutoGame> {
  VideoPokerScene({this.random, PokerAnalyzer? analyzer})
    : analyzer = analyzer ?? _isolateAnalyzer;

  final math.Random? random;
  final PokerAnalyzer analyzer;

  late final VideoPokerSession session = VideoPokerSession(
    game.wallet,
    random: random,
  );

  static const double cardY = 156;
  static const double cardGap = 3;

  late double top;
  late double x0;
  late final ChipCounter counter;
  late final BetSelector bets;
  late final PixelButton _main;
  late final PixelButton _asIs;
  late final PixelButton _fix;
  late final PixelButton _trainerButton;

  /// Cuándo se destapa cada carta (segundos de escena); antes se ve el dorso.
  final List<double> _revealAt = List.filled(5, 0);
  double _t = 0;
  bool _dealtOnce = false;

  /// Análisis de la mano repartida (solo con el entrenador).
  HandAnalysis? analysis;
  int _analysisFor = 0;

  /// El entrenador encontró un descarte mejor y espera a que decidas.
  bool reviewing = false;

  /// Mensaje del entrenador tras decidir.
  String? trainerNote;
  bool trainerGood = false;
  int trainerHits = 0;
  int trainerTotal = 0;

  /// Lo que guardaste al pulsar CAMBIAR (para comparar su valor).
  int chosenMask = 0;

  bool get trainer => game.settings.pokerTrainer;
  bool get revealing => _revealAt.any((t) => t > _t);

  double cardX(int i) => x0 + 4 + i * (CardArt.bigW + cardGap);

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
    counter = ChipCounter(position: Vector2(x0 + 60, top + 6));
    add(counter);
    _trainerButton = PixelButton(
      label: '',
      size: Vector2(80, 16),
      position: Vector2(x0 + 158, top + 6),
      color: Palette.wood,
      onPressed: () {
        game.settings.pokerTrainer = !trainer;
        if (trainer && session.phase == PokerPhase.descarte) _analyze();
      },
    );
    add(_trainerButton);

    for (var i = 0; i < 5; i++) {
      add(_CardSlot(this, i));
    }

    bets = BetSelector(
      steps: VideoPokerSession.bets,
      position: Vector2(x0 + 4, top + 392),
    );
    add(bets);
    _main = PixelButton(
      label: 'REPARTIR',
      size: Vector2(232, 24),
      position: Vector2(x0 + 4, top + 420),
      sound: null,
      onPressed: press,
    );
    _asIs = PixelButton(
      label: 'CAMBIAR ASÍ',
      size: Vector2(114, 24),
      position: Vector2(x0 + 4, top + 420),
      color: Palette.wood,
      sound: null,
      onPressed: changeAnyway,
    );
    _fix = PixelButton(
      label: 'CORREGIR',
      size: Vector2(114, 24),
      position: Vector2(x0 + 122, top + 420),
      sound: Sfx.cardSlide,
      onPressed: correct,
    );
    addAll([_main, _asIs, _fix]);
  }

  /// REPARTIR o CAMBIAR, según la fase.
  void press() {
    if (revealing || reviewing) return;
    if (session.phase == PokerPhase.descarte) {
      change();
    } else {
      deal();
    }
  }

  void deal() {
    if (!session.deal(bets.value)) return;
    _dealtOnce = true;
    analysis = null;
    trainerNote = null;
    reviewing = false;
    for (var i = 0; i < 5; i++) {
      _revealAt[i] = _t + 0.12 + i * 0.08;
    }
    game.sounds.play(Sfx.cardShuffle, volume: 0.5);
    if (trainer) _analyze();
  }

  void _analyze() {
    final id = ++_analysisFor;
    final hand = session.hand;
    analyzer(hand).then((a) {
      if (id == _analysisFor) analysis = a;
    }).ignore();
  }

  /// CORREGIR: cambia ya con el mejor descarte (la mano cuenta como fallo).
  void correct() {
    final a = analysis;
    if (a == null || !reviewing) return;
    session.hold(a.recommended);
    _draw();
  }

  /// CAMBIAR ASÍ: cambia con tu descarte aunque no fuera el mejor.
  void changeAnyway() {
    if (reviewing) _draw();
  }

  /// CAMBIAR: con el entrenador, antes se comprueba el descarte.
  void change() {
    if (!trainer) {
      _draw();
      return;
    }
    final a = analysis;
    if (a == null) return; // aún analizando: el botón lo indica
    trainerTotal++;
    final mask = session.holdMask;
    chosenMask = mask;
    if (a.isOptimal(mask)) {
      trainerHits++;
      trainerGood = true;
      trainerNote = 'DESCARTE ÓPTIMO';
      _draw(keepNote: true);
    } else {
      trainerGood = false;
      trainerNote = 'MEJOR: ${explainHold(a.hand, a.recommended)}';
      reviewing = true;
      if (game.settings.vibration) HapticFeedback.lightImpact();
    }
  }

  void _draw({bool keepNote = false}) {
    if (session.phase != PokerPhase.descarte) return;
    final keep = List.of(session.held);
    if (!keepNote && !reviewing) trainerNote = null;
    reviewing = false;
    final win = session.draw();
    counter.hidden = win;
    var k = 0;
    for (var i = 0; i < 5; i++) {
      if (!keep[i]) _revealAt[i] = _t + 0.15 + 0.1 * k++;
    }
    if (k > 0) game.sounds.play(Sfx.cardSlide, volume: 0.6);
  }

  @override
  void update(double dt) {
    final wasRevealing = revealing;
    _t += dt;
    if (wasRevealing && !revealing) {
      if (session.phase == PokerPhase.resultado) {
        if (counter.hidden > 0) {
          game.celebrate(counter.hidden, session.bet);
          counter.hidden = 0;
        }
        game.recordRound(
          RoundEvent(
            GameId.videoPoker,
            wagered: session.bet,
            payout: session.win,
            tags: {if (session.result == PokerHand.escaleraReal) 'real'},
          ),
        );
      }
    }
    final phase = session.phase;
    final waiting = trainer && phase == PokerPhase.descarte && analysis == null;
    _trainerButton.label = trainer ? 'ENTRENA SÍ' : 'ENTRENA NO';
    _trainerButton.enabled = !reviewing;
    bets.enabled = phase != PokerPhase.descarte && !revealing;
    _main.label = switch (phase) {
      PokerPhase.descarte => waiting ? 'ANALIZANDO...' : 'CAMBIAR',
      _ => _dealtOnce ? 'OTRA MANO' : 'REPARTIR',
    };
    _main.enabled =
        !revealing &&
        !waiting &&
        (phase == PokerPhase.descarte || bets.value > 0);
    _main.position.y = reviewing ? -200 : top + 420;
    _asIs.position.y = reviewing ? top + 420 : -200;
    _fix.position.y = _asIs.position.y;
  }

  /// La carta [i] se ve ya de cara.
  bool shown(int i) => session.hand.isNotEmpty && _revealAt[i] <= _t;

  PlayingCard playingCard(int id) => PlayingCard(
    value: PlayingCard.values[rankOf(id) - 2],
    suit: const [
      Suit.hearts,
      Suit.diamonds,
      Suit.clubs,
      Suit.spades,
    ][suitOf(id)],
  );
}

/// Una carta de la mano: se toca para guardarla.
class _CardSlot extends PositionComponent with TapCallbacks {
  _CardSlot(this.s, this.i) : super(priority: 2);

  final VideoPokerScene s;
  final int i;
  final _held = PixelFont.body(color: Palette.goldLight);
  final _best = PixelFont.body(color: Palette.ink);

  @override
  Future<void> onLoad() async {
    position = Vector2(s.cardX(i), s.top + VideoPokerScene.cardY);
    size = Vector2(CardArt.bigW, CardArt.bigH + 16);
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (s.session.phase != PokerPhase.descarte || s.revealing || s.reviewing) {
      return;
    }
    s.session.toggle(i);
    s.game.sounds.play(Sfx.cardPlace, volume: 0.5);
  }

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final hand = s.session.hand;
    if (hand.isEmpty) {
      // Antes de la primera mano: dorsos.
      CardArt.drawBig(c, s.playingCard(0), 0, 0, faceUp: false);
      return;
    }
    final held = s.session.held[i] && s.session.phase == PokerPhase.descarte;
    final dy = held ? -4.0 : 0.0;
    CardArt.drawBig(c, s.playingCard(hand[i]), 0, dy, faceUp: s.shown(i));
    if (held) {
      _held.render(
        c,
        'GUARDA',
        Vector2(CardArt.bigW / 2, CardArt.bigH + 4),
        anchor: Anchor.center,
      );
    }
    // El entrenador marca las cartas del mejor descarte.
    final a = s.analysis;
    if (s.reviewing && a != null && a.recommended & (1 << i) != 0) {
      Px.rect(c, 0, CardArt.bigH + 9, CardArt.bigW, 7, Palette.gold);
      _best.render(
        c,
        'MEJOR',
        Vector2(CardArt.bigW / 2, CardArt.bigH + 12),
        anchor: Anchor.center,
      );
    }
  }
}

/// Mesa: tabla de pagos, resultado y mensajes del entrenador.
class _Table extends Component with HasGameReference<BakutoGame> {
  _Table(this.s) : super(priority: -10);

  final VideoPokerScene s;
  final _title = PixelFont.title(color: Palette.goldLight);
  final _text = PixelFont.body(color: Palette.paper);
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _dim = PixelFont.body(color: Palette.grey);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _ink = PixelFont.body(color: Palette.ink);
  final _good = PixelFont.body(color: Palette.neonCyan);
  final _bad = PixelFont.body(color: Palette.lanternGlow);
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final c = canvas;
    final w = game.size.x;
    final top = s.top;
    final x0 = s.x0;
    Px.rect(c, 0, 0, w, game.size.y, Palette.woodDark);
    // Pantalla de la máquina.
    Px.rect(c, 0, top + 26, w, 354, Palette.wood);
    Px.rect(c, 2, top + 28, w - 4, 350, Palette.nightBlue);

    // Tabla de pagos para la apuesta actual (resalta la jugada que salió).
    final session = s.session;
    final bet = session.phase == PokerPhase.apuesta || session.bet == 0
        ? s.bets.value
        : session.bet;
    final settled = session.phase == PokerPhase.resultado && !s.revealing;
    final px = x0 + 8;
    final py = top + 34;
    Px.box(c, px, py, 224, 112, fill: Palette.night, border: Palette.goldDark);
    const order = [
      PokerHand.escaleraReal,
      PokerHand.escaleraColor,
      PokerHand.poker,
      PokerHand.full,
      PokerHand.color,
      PokerHand.escalera,
      PokerHand.trio,
      PokerHand.doblePareja,
      PokerHand.jotas,
    ];
    final blink = (_t * 3).floor().isEven;
    for (final (k, h) in order.indexed) {
      final y = py + 6 + k * 11.0;
      final lit = settled && session.result == h;
      if (lit && blink) Px.rect(c, px + 3, y - 1, 218, 10, Palette.gold);
      final paint = lit && blink ? _ink : (k == 0 ? _gold : _text);
      paint.render(c, h.label, Vector2(px + 8, y));
      paint.render(
        c,
        formatChips(h.pays * math.max(bet, 1)),
        Vector2(px + 216, y),
        anchor: Anchor.topRight,
      );
    }

    // Resultado.
    final ry = top + VideoPokerScene.cardY + CardArt.bigH + 26;
    if (settled) {
      if (session.win > 0) {
        _title.render(
          c,
          session.result.label,
          Vector2(w / 2, ry),
          anchor: Anchor.center,
        );
        _gold.render(
          c,
          'GANAS ${formatChips(session.win)}',
          Vector2(w / 2, ry + 16),
          anchor: Anchor.center,
        );
      } else {
        _grey.render(
          c,
          'SIN PREMIO',
          Vector2(w / 2, ry),
          anchor: Anchor.center,
        );
      }
    } else if (session.phase == PokerPhase.descarte &&
        !s.revealing &&
        !s.reviewing) {
      final now = evaluate(session.hand);
      _grey.render(
        c,
        now == PokerHand.nada
            ? 'TOCA LAS CARTAS QUE QUIERES GUARDAR'
            : 'TIENES ${now.label}',
        Vector2(w / 2, ry),
        anchor: Anchor.center,
      );
    } else if (session.phase == PokerPhase.apuesta) {
      _grey.render(
        c,
        'ELIGE LA APUESTA Y REPARTE',
        Vector2(w / 2, ry),
        anchor: Anchor.center,
      );
    }

    // Entrenador.
    if (s.trainer) {
      final ty = top + 312;
      Px.box(c, x0 + 8, ty, 224, 58, fill: Palette.night, border: Palette.dusk);
      _dim.render(c, 'ENTRENADOR', Vector2(x0 + 14, ty + 5));
      _dim.render(
        c,
        'ACIERTOS ${s.trainerHits}/${s.trainerTotal}',
        Vector2(x0 + 226, ty + 5),
        anchor: Anchor.topRight,
      );
      final note = s.trainerNote;
      final a = s.analysis;
      if (note != null) {
        (s.trainerGood ? _good : _bad).render(
          c,
          s.trainerGood ? note : 'NO ERA LO MEJOR',
          Vector2(x0 + 14, ty + 20),
        );
        if (!s.trainerGood) {
          _text.render(c, note, Vector2(x0 + 14, ty + 32));
        }
        if (a != null && !s.trainerGood) {
          final mine = a.holds[s.chosenMask];
          _grey.render(
            c,
            'VALOR: TUYO ${_ev(mine)} · MEJOR ${_ev(a.best)}',
            Vector2(x0 + 14, ty + 44),
          );
        } else if (a != null) {
          _grey.render(
            c,
            'VALOR ESPERADO ${_ev(a.best)} VECES LA APUESTA',
            Vector2(x0 + 14, ty + 32),
          );
        }
      } else if (session.phase == PokerPhase.descarte) {
        _grey.render(
          c,
          a == null
              ? 'CALCULANDO EL MEJOR DESCARTE...'
              : 'ELIGE Y PULSA CAMBIAR:',
          Vector2(x0 + 14, ty + 20),
        );
        if (a != null) {
          _grey.render(
            c,
            'TE DIRÉ SI ERA EL ÓPTIMO.',
            Vector2(x0 + 14, ty + 32),
          );
        }
      } else {
        _grey.render(
          c,
          'COMPRUEBA CADA DESCARTE CON',
          Vector2(x0 + 14, ty + 20),
        );
        _grey.render(
          c,
          'TODAS LAS ROBADAS POSIBLES.',
          Vector2(x0 + 14, ty + 32),
        );
      }
    }

    _dim.render(
      c,
      'JOTAS O MÁS 9/6 · RTP 99,5 % JUGANDO BIEN',
      Vector2(w / 2, top + 456),
      anchor: Anchor.center,
    );
    _dim.render(
      c,
      'SIN DINERO REAL',
      Vector2(w / 2, top + 468),
      anchor: Anchor.center,
    );
  }

  String _ev(HoldValue h) => h.expected.toStringAsFixed(2).replaceAll('.', ',');
}
