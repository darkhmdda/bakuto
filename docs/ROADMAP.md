# Bakuto: hoja de ruta

> **Bakuto** (博徒): el jugador profesional de las casas de juego clandestinas del Japón antiguo.
> Juego de casino **simulado** para Android, en **pixel art**, **sin dinero real**.

Cada fase termina con algo **jugable en el móvil**. No se empieza una fase hasta cerrar la anterior.
Las casillas `[ ]` se marcan a medida que avanzamos.

---

## Decisiones base

| Tema | Decisión |
|---|---|
| Motor | **Flutter + Flame** (Dart). Supabase solo en la fase 7 y opcional. |
| Lógica de cartas | `card_table_engine` (MIT) para blackjack y Hold'em; `poker` (Apache‑2.0) para equidades. El resto lo escribimos nosotros. |
| Pantalla | Vertical. Lienzo base de **270×480 px** escalado por enteros (×3 = 810×1440, ×4 = 1080×1920), con márgenes que crecen en pantallas más alargadas. Se valida en la fase 0. |
| Render | `FilterQuality.none`, posiciones redondeadas a píxel entero, sin rotar sprites pixel. |
| Dirección de arte | Garito japonés nocturno: farolillos, neón, tatamis y fieltro. Paleta limitada (≈32 colores). Estilo adulto, sin mascotas infantiles. |
| Assets | CC0 primero (Kenney: cartas pixel, sonidos de casino). Lo que falte, lo dibujamos. Todo queda registrado en `CREDITS.md`. |
| Economía | Fichas virtuales **que nunca se compran ni se canjean**. Recarga gratuita diaria si te quedas sin fichas. |
| Calidad | Cada juego lleva tests de reglas y una **simulación de RTP** (≥100 000 rondas) antes de darlo por terminado. |

---

## Fase 0: Cimientos

Objetivo: abrir la app y ver el garito vacío, con el saldo funcionando.

- [ ] Proyecto Flutter + Flame, paquete `com.<tu-usuario>.bakuto`
- [ ] Configuración pixel perfect (lienzo 270×480, escalado entero y bandas)
- [ ] Paleta de colores y fuente pixel (OFL)
- [ ] Pantalla de aviso: "Solo entretenimiento · Sin dinero real · Mayores de 18"
- [ ] Menú principal (el vestíbulo del garito) con las puertas de los juegos
- [ ] Monedero compartido (saldo guardado en el móvil) y recarga diaria
- [ ] Gestor de sonido (efectos de Kenney) y ajustes básicos (volumen, vibración)
- [ ] Componentes comunes: botón pixel, panel, contador de fichas, selector de apuesta
- [ ] CI en GitHub Actions: `flutter analyze` + `flutter test`
- [ ] `CREDITS.md` y pantalla de créditos y licencias

**Listo cuando:** se instala en Android, muestra el vestíbulo y el saldo persiste al cerrar la app.

## Fase 1: Blackjack

- [ ] Integrar `card_table_engine` (confirmar antes su licencia y su versión)
- [ ] Mesa: crupier, hasta 1 mano del jugador; pedir, plantarse, doblar, dividir y seguro
- [ ] Animación de reparto y volteo de cartas (escalado en X, sin rotación)
- [ ] Reglas visibles (3:2, el crupier se planta en 17)
- [ ] Modo consejo opcional: muestra la jugada de estrategia básica
- [ ] Tests y simulación de RTP

## Fase 2: Tragaperras

- [ ] Máquina de 3 rodillos y 1 línea (después, 5×3 con líneas)
- [ ] Rodillos con desplazamiento vertical a píxel entero
- [ ] Tabla de pagos y RTP objetivo **documentado** (≈95 %)
- [ ] Sin trucos de *casi gana* forzados
- [ ] Símbolos pixel con temática Bakuto (sake, farolillo, koi, daruma…)

## Fase 3: Ruleta

- [ ] Ruleta europea (37) y americana (38)
- [ ] Tapete de apuestas táctil: plenos, caballos, docenas, rojo/negro…
- [ ] Rueda con giro en frames pre‑dibujados (no rotar el sprite)
- [ ] Historial de números y estadísticas de la sesión

## Fase 4: Vídeo póker y rasca y gana

- [ ] Vídeo póker Jacks or Better 9/6 (lógica portada de `murbar/jacks-or-better`, MIT)
- [ ] Modo entrenador: indica si el descarte fue óptimo
- [ ] Rasca y gana con máscara pixel propia (se borra por bloques de píxeles)

## Fase 5: Texas Hold'em contra bots

- [ ] Mesa de 6 jugadores no‑limit con `card_table_engine`
- [ ] Bots con personalidades distintas
- [ ] Botes laterales, all‑in y showdown animado
- [ ] Calculadora de probabilidades opcional (paquete `poker`)
- [ ] Ajuste de UI para que la mesa se lea bien en 270×480

## Fase 6: Mesas extra

Se elige según las ganas; no hace falta hacerlas todas.

- [ ] Chō‑han (丁半): par o impar con dos dados, el juego clásico de los bakuto
- [ ] Baccarat
- [ ] Craps (referencia de reglas: `Guarrdon/craps`, MIT)
- [ ] Keno (referencia: `open-keno`, Apache‑2.0)

## Fase 7: Progresión y online (opcional)

- [ ] Estadísticas por juego y logros
- [ ] Rangos de bakuto (de novato a oyabun) según las partidas jugadas, **no** según el dinero
- [ ] Supabase: cuenta, copia del saldo en la nube y rankings
- [ ] Nada de lo online permite comprar ni transferir fichas

## Fase 8: Pulido y publicación

- [ ] Icono, pantalla de carga, música y transiciones
- [ ] Pruebas en varios tamaños de pantalla y en móviles modestos
- [ ] Ficha de Play Store: capturas, descripción y política de privacidad
- [ ] Cuestionario de clasificación: **apuestas simuladas = sí**, público 18+, fuera del programa Familias
- [ ] Sin anuncios de apuestas reales ni enlaces a casinos
- [ ] Prueba interna, después prueba cerrada y, por último, producción

---

## Reglas que no se rompen

1. Las fichas **nunca** se venden ni se canjean por nada de valor.
2. Nada de código GPL/AGPL ni de repos sin licencia: solo se **leen** como referencia.
3. Todo asset de terceros se registra en `CREDITS.md` con su licencia.
4. Las probabilidades y los RTP son honestos y están documentados.
