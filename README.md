# Bakuto 博徒

Juego de casino **simulado** en **pixel art** para Android, ambientado en un garito japonés nocturno.

> Solo entretenimiento. Sin dinero real. Las fichas no se pueden comprar ni canjear por nada de valor. Para mayores de 18 años.

<p align="center">
  <img src="docs/capturas/aviso.png" width="240" alt="Aviso inicial">
  <img src="docs/capturas/vestibulo.png" width="240" alt="Vestíbulo del garito">
</p>

## Juegos previstos

Blackjack · Tragaperras · Ruleta · Vídeo póker · Rasca y gana · Texas Hold'em · Chō‑han · Baccarat · Craps · Keno

## Tecnología

- Flutter + Flame (Dart)
- Pixel art con escalado entero que llena la pantalla (zona segura de 240×480)
- Supabase (opcional, para cuentas y rankings)

## Instalar

Descarga el último `.apk` desde [Releases](https://github.com/darkhmdda/bakuto/releases) e instálalo en tu Android. Si ya lo tienes, se instala encima y conservas tus fichas
(hay que permitir instalar apps de origen desconocido). Más detalles en [docs/RELEASES.md](docs/RELEASES.md).

## Desarrollo

```bash
flutter pub get
flutter test                          # tests
flutter run                           # en un móvil o emulador
flutter test tool/screenshot_test.dart  # capturas en build/screenshots/
```

## Estado

En desarrollo. Consulta la [hoja de ruta](docs/ROADMAP.md).
