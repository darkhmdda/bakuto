# Bakuto: guía para el asistente

- Idioma: todo (código comentado, docs, textos del juego, commits) en **español**.
- Stack: Flutter + Flame. Lienzo pixel de 270×480 (hasta 600 de alto) con escalado entero (`lib/core/pixel.dart`, `lib/app.dart`).
- Dibujo: solo a píxel entero y sin suavizado (`Px` en `lib/game/ui/pixel_draw.dart`); colores solo de `Palette`. No rotar sprites pixel.
- Texto del juego en MAYÚSCULAS con Silkscreen (8 px); kanji y títulos con DotGothic16 (16 px). Silkscreen no tiene macrones (Ō): escribir "CHO-HAN".
- Lógica de juego en Dart puro y testeable, separada de los componentes de Flame. Cada juego necesita tests de reglas y una simulación de RTP.
- Las fichas nunca se compran ni se canjean. Nada de código GPL/AGPL ni de repos sin licencia.
- Todo asset de terceros va a `CREDITS.md` y a la pantalla de créditos.
- Antes de hacer commit: `flutter analyze` y `flutter test` sin errores.
- Plan de trabajo: `docs/ROADMAP.md` (marcar las casillas al terminar).
