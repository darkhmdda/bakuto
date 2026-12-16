import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../../core/pixel.dart';
import '../../core/progress.dart';
import '../bakuto_game.dart';
import '../ui/chip_counter.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';
import '../ui/pixel_scroll.dart';

/// Vestíbulo → LOGROS: rango, logros y estadísticas de cada mesa.
class AchievementsScene extends Component with HasGameReference<BakutoGame> {
  late AchievementsList list;

  @override
  Future<void> onLoad() async {
    final top = game.safeTop;
    final w = game.size.x;
    final x0 = ((w - kBaseWidth) / 2).floorToDouble();
    add(NightBackdrop(lanterns: false));
    add(
      TextComponent(
        text: 'LOGROS',
        textRenderer: PixelFont.title(color: Palette.goldLight),
        anchor: Anchor.center,
        position: Vector2(w / 2, top + 16),
      ),
    );
    add(
      list = AchievementsList(
        position: Vector2(x0 + 4, top + 32),
        size: Vector2(kBaseWidth - 8, 410),
      ),
    );
    const bw = 190.0;
    add(
      PixelButton(
        label: 'VOLVER',
        size: Vector2(bw, 22),
        position: Vector2((w - bw) / 2, top + 450),
        onPressed: game.goBack,
      ),
    );
  }
}

/// Lista deslizable: tarjeta del rango, logros y estadísticas.
class AchievementsList extends PositionComponent
    with
        HasGameReference<BakutoGame>,
        DragCallbacks,
        TapCallbacks,
        PixelScroll {
  AchievementsList({super.position, super.size});

  static const _rankH = 64.0;
  static const _lineH = 10.0;
  static const _pad = 6.0;
  static const _statH = 30.0;

  final _title = PixelFont.title(color: Palette.paper);
  final _text = PixelFont.body();
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _dim = PixelFont.body(color: Palette.grey);

  Progress get p => game.progress;

  /// Descripciones ya cortadas en líneas (medir texto es caro).
  final Map<String, List<String>> _wrapped = {};

  List<String> _wrap(String text) => _wrapped[text] ??= _measureWrap(text);

  List<String> _measureWrap(String text) {
    final maxW = size.x - 2 * _pad - 30;
    final measure = PixelFont.body();
    final out = <String>[];
    var line = '';
    for (final word in text.split(' ')) {
      final next = line.isEmpty ? word : '$line $word';
      if (line.isNotEmpty && measure.getLineMetrics(next).width > maxW) {
        out.add(line);
        line = word;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) out.add(line);
    return out;
  }

  double _rowH(Achievement a) => 16 + _wrap(a.description).length * _lineH + 4;

  double get _achievementsH =>
      kAchievements.fold(0.0, (t, a) => t + _rowH(a) + 3);

  @override
  double get contentHeight =>
      _rankH +
      8 +
      16 +
      _achievementsH +
      8 +
      16 +
      GameId.values.length * (_statH + 3);

  @override
  void onTapDown(TapDownEvent event) => velocity = 0;

  @override
  void render(Canvas canvas) {
    final c = canvas;
    beginScroll(c);
    final w = size.x;
    var y = 0.0;

    // Rango.
    Px.box(
      c,
      0,
      y,
      w,
      _rankH,
      fill: Palette.woodDark,
      border: Palette.gold,
      highlight: Palette.goldLight,
    );
    _medal(c, 8, y + 10, true);
    _dim.render(c, 'RANGO', Vector2(42, y + 8));
    _title.render(c, p.rank.title, Vector2(42, y + 16));
    final next = p.nextRank;
    final played = p.totalPlayed;
    const barX = 8.0, barW = 212.0;
    final barY = y + 50;
    Px.rect(c, barX, barY, barW, 7, Palette.ink);
    if (next == null) {
      Px.rect(c, barX + 1, barY + 1, barW - 2, 5, Palette.gold);
      _grey.render(
        c,
        '$played RONDAS · RANGO MÁXIMO',
        Vector2(barX, barY - 11),
      );
    } else {
      final from = p.rank.rounds;
      final k = (played - from) / (next.rounds - from);
      Px.rect(
        c,
        barX + 1,
        barY + 1,
        ((barW - 2) * k.clamp(0, 1)).roundToDouble(),
        5,
        Palette.gold,
      );
      _grey.render(
        c,
        '${formatChips(played)} / ${formatChips(next.rounds)} RONDAS'
        ' PARA ${next.title}',
        Vector2(barX, barY - 11),
      );
    }
    _gold.render(
      c,
      '${p.unlockedCount}/${kAchievements.length}',
      Vector2(w - 8, y + 10),
      anchor: Anchor.topRight,
    );
    y += _rankH + 8;

    // Logros.
    _gold.render(c, 'LOGROS', Vector2(2, y + 2));
    y += 16;
    for (final a in kAchievements) {
      final h = _rowH(a);
      final on = p.unlocked(a.id);
      Px.box(
        c,
        0,
        y,
        w,
        h,
        fill: on ? Palette.wood : Palette.nightBlue,
        highlight: on ? Palette.woodLight : null,
      );
      _badge(c, 5, y + 4, on);
      (on ? _text : _grey).render(c, a.title, Vector2(30, y + 5));
      var ly = y + 16;
      for (final line in _wrap(a.description)) {
        (on ? _grey : _dim).render(c, line, Vector2(30, ly));
        ly += _lineH;
      }
      y += h + 3;
    }
    y += 8;

    // Estadísticas.
    _gold.render(c, 'ESTADÍSTICAS', Vector2(2, y + 2));
    y += 16;
    for (final g in GameId.values) {
      final s = p.stats(g);
      Px.box(c, 0, y, w, _statH, fill: Palette.woodDark);
      _text.render(c, g.label, Vector2(6, y + 5));
      _grey.render(
        c,
        '${formatChips(s.played)} ${s.played == 1 ? 'RONDA' : 'RONDAS'}',
        Vector2(w - 6, y + 5),
        anchor: Anchor.topRight,
      );
      final pct = s.played == 0 ? 0 : (s.won * 100 / s.played).round();
      _dim.render(
        c,
        s.played == 0
            ? 'SIN JUGAR TODAVÍA'
            : 'GANADAS $pct % · MEJOR +${formatChips(s.bestWin)}'
                  ' · RACHA ${s.bestStreak}',
        Vector2(6, y + 17),
      );
      y += _statH + 3;
    }
    c.restore();
  }

  /// Medalla grande del rango (22×22).
  void _medal(Canvas c, double x, double y, bool rank) {
    Px.rect(c, x + 5, y, 4, 7, Palette.neonCyan);
    Px.rect(c, x + 13, y, 4, 7, Palette.neonPink);
    Px.disc(c, x + 11, y + 13, 8, Palette.ink);
    Px.disc(c, x + 11, y + 13, 7, Palette.lanternDark);
    Px.disc(c, x + 11, y + 13, 5, Palette.lantern);
    Px.rect(c, x + 10, y + 10, 3, 7, Palette.paper);
    Px.rect(c, x + 8, y + 12, 7, 3, Palette.paper);
  }

  /// Sello del logro (18×18): dorado si está conseguido, gris con candado
  /// si no.
  void _badge(Canvas c, double x, double y, bool on) {
    Px.disc(c, x + 9, y + 9, 9, Palette.ink);
    Px.disc(c, x + 9, y + 9, 8, on ? Palette.goldDark : Palette.dusk);
    Px.disc(c, x + 9, y + 9, 6, on ? Palette.gold : Palette.grey);
    if (on) {
      Px.rect(c, x + 8, y + 5, 3, 9, Palette.goldLight);
      Px.rect(c, x + 5, y + 8, 9, 3, Palette.goldLight);
    } else {
      // Candado.
      Px.rect(c, x + 7, y + 4, 5, 1, Palette.ink);
      Px.rect(c, x + 6, y + 5, 1, 4, Palette.ink);
      Px.rect(c, x + 12, y + 5, 1, 4, Palette.ink);
      Px.rect(c, x + 5, y + 9, 9, 6, Palette.ink);
      Px.rect(c, x + 9, y + 11, 1, 2, Palette.grey);
    }
  }
}
