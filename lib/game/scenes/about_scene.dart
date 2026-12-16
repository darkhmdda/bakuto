import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/changelog.dart';
import '../../core/pixel.dart';
import '../../core/sound.dart';
import '../../core/version.dart';
import '../bakuto_game.dart';
import '../ui/night_backdrop.dart';
import '../ui/pixel_button.dart';
import '../ui/pixel_draw.dart';

/// Ajustes → Acerca de: versión instalada, enlace a las descargas y las notas
/// de cada versión (se despliegan al tocarlas; la lista se desliza).
class AboutScene extends Component with HasGameReference<BakutoGame> {
  @override
  Future<void> onLoad() async {
    final top = game.safeTop;
    final w = game.size.x;
    final x0 = ((w - kBaseWidth) / 2).floorToDouble();
    final logo = Sprite(await game.images.load('logo.png'));

    add(NightBackdrop(lanterns: false));
    add(
      TextComponent(
        text: 'ACERCA DE',
        textRenderer: PixelFont.title(color: Palette.goldLight),
        anchor: Anchor.center,
        position: Vector2(w / 2, top + 16),
      ),
    );
    add(
      AboutList(
        logo: logo,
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
        onPressed: game.router.pop,
      ),
    );
  }
}

/// Lista deslizable con la cabecera, el enlace y las notas de versión.
class AboutList extends PositionComponent
    with HasGameReference<BakutoGame>, DragCallbacks, TapCallbacks {
  AboutList({required this.logo, super.position, super.size});

  final Sprite logo;

  /// Versiones desplegadas: al entrar, la más nueva.
  final Set<String> expanded = {
    if (kChangelog.isNotEmpty) kChangelog.first.version,
  };

  double scroll = 0;

  final _name = PixelFont.title(color: Palette.paper);
  final _text = PixelFont.body();
  final _grey = PixelFont.body(color: Palette.greyLight);
  final _dim = PixelFont.body(color: Palette.grey);
  final _gold = PixelFont.body(color: Palette.goldLight);
  final _logoPaint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  static const _cardY = 78.0;
  static const _cardH = 44.0;
  static const _notesY = 136.0;
  static const _lineH = 11.0;
  static const _pad = 8.0;

  /// Altura del bloque de una versión (cabecera y, si está abierta, notas).
  double _noteHeight(ReleaseNote n) {
    if (!expanded.contains(n.version)) return 30;
    final lines = n.items.fold<int>(0, (t, i) => t + _wrap(i).length);
    return 30 + lines * _lineH + n.items.length * 3 + 4;
  }

  double get contentHeight =>
      _notesY + 16 + kChangelog.fold(0.0, (t, n) => t + _noteHeight(n) + 4);

  double get maxScroll => math.max(0, contentHeight - size.y);

  /// Líneas ya cortadas de cada nota: medir texto es caro y antes se hacía
  /// en cada fotograma.
  final Map<String, List<String>> _wrapped = {};

  /// Corta [text] en líneas que caben junto a la viñeta.
  List<String> _wrap(String text) => _wrapped[text] ??= _measureWrap(text);

  List<String> _measureWrap(String text) {
    final maxW = size.x - 2 * _pad - 10;
    // Un TextPaint aparte para medir, así no llena la caché del de pintar.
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

  // --- Gestos -----------------------------------------------------------------

  /// Velocidad del desplazamiento con inercia (píxeles del juego por segundo).
  double velocity = 0;
  bool _dragging = false;
  double _clock = 0;
  double _lastDrag = 0;

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    _dragging = true;
    velocity = 0;
    _lastDrag = _clock;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    final dy = -event.localDelta.y;
    scroll = (scroll + dy).clamp(0, maxScroll);
    // Velocidad suavizada; varios eventos en el mismo fotograma cuentan como
    // un intervalo mínimo para no disparar la cifra.
    final dt = math.max(1 / 120, _clock - _lastDrag);
    velocity = 0.6 * (dy / dt) + 0.4 * velocity;
    _lastDrag = _clock;
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _dragging = false;
    // Si el dedo se paró antes de soltar, no hay inercia.
    if (_clock - _lastDrag > 0.08) velocity = 0;
    velocity = velocity.clamp(-1500, 1500);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _dragging = false;
    velocity = 0;
  }

  @override
  void update(double dt) {
    _clock += dt;
    if (_dragging || velocity == 0) return;
    final next = scroll + velocity * dt;
    scroll = next.clamp(0, maxScroll);
    velocity *= math.exp(-3.5 * dt);
    if (velocity.abs() < 6 || scroll != next) velocity = 0;
  }

  @override
  void onTapDown(TapDownEvent event) {
    // Tocar la lista frena la inercia.
    velocity = 0;
  }

  @override
  void onTapUp(TapUpEvent event) {
    final y = event.localPosition.y + scroll;
    if (y >= _cardY && y < _cardY + _cardH) {
      _feedback();
      openReleases();
      return;
    }
    var ny = _notesY + 16;
    for (final n in kChangelog) {
      final h = _noteHeight(n);
      if (y >= ny && y < ny + h) {
        _feedback();
        if (!expanded.remove(n.version)) expanded.add(n.version);
        scroll = scroll.clamp(0, maxScroll);
        return;
      }
      ny += h + 4;
    }
  }

  void _feedback() {
    if (game.settings.vibration) HapticFeedback.selectionClick();
    game.sounds.play(Sfx.click, volume: 0.6);
  }

  /// Abre la página de versiones de GitHub en el navegador.
  static Future<void> openReleases() async {
    try {
      await launchUrl(
        Uri.parse(kReleasesUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Sin navegador no hay nada que hacer; el juego sigue igual.
    }
  }

  // --- Dibujo -----------------------------------------------------------------

  @override
  void render(Canvas canvas) {
    final c = canvas;
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, size.x, size.y));
    // Se desplaza a píxel físico (no a píxel del juego, que en un móvil son
    // 3 o 4 físicos y daba saltos): todo se mueve junto y sigue nítido.
    final k = game.pixelScale;
    c.translate(0, -(scroll * k).roundToDouble() / k);

    // Cabecera: icono, nombre y versión.
    logo.render(
      c,
      position: Vector2(4, 4),
      size: Vector2.all(64),
      overridePaint: _logoPaint,
    );
    _name.render(c, 'BAKUTO', Vector2(80, 10));
    _grey.render(
      c,
      'VERSIÓN ${kAppVersion.toUpperCase()} · ANDROID',
      Vector2(80, 34),
    );
    _dim.render(c, 'CASINO PIXEL SIN DINERO REAL', Vector2(80, 48));

    // Enlace a las descargas.
    final w = size.x;
    Px.box(
      c,
      0,
      _cardY,
      w,
      _cardH,
      fill: Palette.nightBlue,
      highlight: Palette.dusk,
    );
    _download(c, 10, _cardY + 14);
    _text.render(c, 'VER LA ÚLTIMA VERSIÓN', Vector2(34, _cardY + 8));
    _grey.render(c, 'NO ESTÁ EN TIENDAS: LOS APK', Vector2(34, _cardY + 20));
    _grey.render(c, 'SE DESCARGAN EN GITHUB', Vector2(34, _cardY + 31));

    // Notas de cada versión.
    _gold.render(c, 'NOVEDADES DE CADA VERSIÓN', Vector2(2, _notesY));
    var y = _notesY + 16;
    for (final n in kChangelog) {
      final h = _noteHeight(n);
      final open = expanded.contains(n.version);
      Px.box(c, 0, y, w, h, fill: Palette.nightBlue, highlight: Palette.dusk);
      _text.render(c, 'V${n.version} · ${n.title}', Vector2(_pad, y + 7));
      _dim.render(c, n.date, Vector2(_pad, y + 18));
      _chevron(c, w - 16, y + 12, open);
      if (open) {
        var ly = y + 32;
        for (final item in n.items) {
          final lines = _wrap(item);
          Px.rect(c, _pad + 1, ly + 3, 2, 2, Palette.gold);
          for (final line in lines) {
            _grey.render(c, line, Vector2(_pad + 10, ly));
            ly += _lineH;
          }
          ly += 3;
        }
      }
      y += h + 4;
    }
    c.restore();

    // Barra de desplazamiento si no cabe todo.
    if (maxScroll > 0) {
      final barH = math.max(16.0, size.y * size.y / contentHeight);
      final barY = (size.y - barH) * scroll / maxScroll;
      Px.rect(c, size.x + 1, barY, 2, barH, Palette.grey);
    }
  }

  /// Flecha de descarga pixel (11×13).
  void _download(Canvas c, double x, double y) {
    const color = Palette.goldLight;
    Px.rect(c, x + 4, y, 3, 7, color);
    Px.rect(c, x + 1, y + 4, 9, 1, color);
    Px.rect(c, x + 2, y + 5, 7, 1, color);
    Px.rect(c, x + 3, y + 6, 5, 1, color);
    Px.rect(c, x + 4, y + 7, 3, 1, color);
    Px.rect(c, x + 5, y + 8, 1, 1, color);
    Px.rect(c, x, y + 10, 1, 3, color);
    Px.rect(c, x + 10, y + 10, 1, 3, color);
    Px.rect(c, x, y + 12, 11, 1, color);
  }

  /// "v" (cerrada) o "^" (abierta), 7×4.
  void _chevron(Canvas c, double x, double y, bool open) {
    for (var i = 0; i < 4; i++) {
      final row = open ? 3 - i : i;
      Px.rect(c, x + i, y + row, 1, 1, Palette.greyLight);
      Px.rect(c, x + 6 - i, y + row, 1, 1, Palette.greyLight);
    }
  }
}
