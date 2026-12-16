# Bakuto: guía para el asistente

- Idioma: todo (código comentado, docs, textos del juego, commits) en **español**.
- Stack: Flutter + Flame. Lienzo pixel con escalado entero que llena la pantalla: zona segura de 240×480 centrada, el lienzo crece hasta 320×720; diseñar todo para que quepa en 240 de ancho (`lib/core/pixel.dart`, `lib/app.dart`).
- Dibujo: solo a píxel entero y sin suavizado (`Px` en `lib/game/ui/pixel_draw.dart`); colores solo de `Palette`. No rotar sprites pixel.
- Texto del juego en MAYÚSCULAS con Silkscreen (8 px); kanji y títulos con DotGothic16 (16 px). Silkscreen no tiene macrones (Ō): escribir "CHO-HAN".
- Lógica de juego en Dart puro y testeable, separada de los componentes de Flame. Cada juego necesita tests de reglas y una simulación de RTP.
- Las fichas nunca se compran ni se canjean. Nada de código GPL/AGPL ni de repos sin licencia.
- Todo asset de terceros va a `CREDITS.md` y a la pantalla de créditos.
- Antes de hacer commit: `flutter analyze` y `flutter test` sin errores.
- Plan de trabajo: `docs/ROADMAP.md` (marcar las casillas al terminar).
- **README:** no actualizarlo con cada cambio. Se renueva cuando un bloque de cambios está terminado (por ejemplo, al cerrar una fase). Sus imágenes se regeneran con los scripts de `docs/readme/herramientas/` (instrucciones en cada script); todo lo que afirme debe comprobarse en el código.
- **Licencia:** PolyForm Strict 1.0.0 (`LICENSE.md`, texto oficial sin modificar). Copyright © darkhmdda.
- **Versiones:** el workflow `Android APK` compila en cada push a main (APK de prueba en Artifacts). No crear versiones solo por cambios de documentación.
- **Notas de versión en la app:** cada versión nueva se añade arriba en `lib/core/changelog.dart` (Ajustes → Acerca de) y `pubspec.yaml` lleva esa misma versión (lo comprueba un test). Las novedades de la release salen de ahí.
- **Ciclo de trabajo hasta la v1.0:** al terminar cada fase del ROADMAP se publica una **pre-release** (Run workflow con versión `0.x.0` y novedades; antes de 1.0.0 sale como pre-release sola). El usuario la prueba en su móvil y cuenta lo que encuentre: se corrige (nueva pre-release `0.x.y` si hace falta) y solo cuando diga que está todo bien se pasa a la fase siguiente. Al completar el ROADMAP, v1.0.0 estable.
- **Recarga de prueba:** solo en versiones 0.x la recarga del vestíbulo da 100.000 fichas sin límite (`kTestBuild` e `isTestVersion` en `lib/core/version.dart`). Desde la 1.0.0 es la recarga diaria normal (lo comprueba `test/wallet_test.dart`).
- **Después de la 1.0:** las versiones nuevas salen como releases estables (`1.x.y`); las posibles mejoras están al final de `docs/ROADMAP.md`.
