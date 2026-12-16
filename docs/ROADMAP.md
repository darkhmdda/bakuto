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
| Pantalla | Vertical. Zona segura de **240×480 px** con escalado entero; el lienzo crece hasta llenar la pantalla (720 de ancho → ×3, 1080 → ×4, 1440 → ×6). Validado en un móvil real en la fase 0. |
| Render | `FilterQuality.none`, posiciones redondeadas a píxel entero, sin rotar sprites pixel. |
| Dirección de arte | Garito japonés nocturno: farolillos, neón, tatamis y fieltro. Paleta limitada (≈32 colores). Estilo adulto, sin mascotas infantiles. |
| Assets | CC0 primero (Kenney: cartas pixel, sonidos de casino). Lo que falte, lo dibujamos. Todo queda registrado en `CREDITS.md`. |
| Economía | Fichas virtuales **que nunca se compran ni se canjean**. Recarga gratuita diaria si te quedas sin fichas. |
| Distribución | **Solo GitHub Releases**: APK firmado que se genera al subir una etiqueta `vX.Y.Z` (ver `docs/RELEASES.md`). No va a Play Store. |
| Calidad | Cada juego lleva tests de reglas y una **simulación de RTP** (≥100 000 rondas) antes de darlo por terminado. |

---

## Fase 0: Cimientos

Objetivo: abrir la app y ver el garito vacío, con el saldo funcionando.

- [x] Proyecto Flutter + Flame, paquete `com.darkhmdda.bakuto`
- [x] Configuración pixel perfect (zona segura 240×480, escalado entero, el lienzo llena la pantalla)
- [x] Paleta de colores y fuentes pixel (Silkscreen y DotGothic16, OFL)
- [x] Pantalla de aviso: "Solo entretenimiento · Sin dinero real · Mayores de 18"
- [x] Menú principal (el vestíbulo del garito) con las puertas de los juegos
- [x] Monedero compartido (saldo guardado en el móvil) y recarga diaria
- [x] Ajustes básicos (sonido, vibración) y vibración al pulsar
- [x] Gestor de sonido con los efectos CC0 de Kenney (Casino Audio)
- [x] Componentes comunes: botón pixel, panel, contador de fichas
- [x] Selector de apuesta común (`BetSelector`; el blackjack usa fichas +10/+50/+100/+500)
- [x] CI en GitHub Actions: `flutter analyze` + `flutter test`
- [x] Release automática: APK firmado en GitHub Releases al subir una etiqueta
- [x] `CREDITS.md` y pantalla de créditos y licencias
- [x] Probar el APK en un móvil real (720×1604)

**Listo cuando:** se instala en Android, muestra el vestíbulo y el saldo persiste al cerrar la app.

## Fase 1: Blackjack

- [x] Integrar `card_table_engine` 0.1.3 (MIT, en `CREDITS.md` y en la pantalla de créditos)
- [x] Mesa: crupier, hasta 1 mano del jugador; pedir, plantarse, doblar, dividir y seguro
- [x] Animación de reparto y volteo de cartas (escalado en X, sin rotación)
- [x] Reglas visibles (3:2, el crupier se planta en 17)
- [x] Modo consejo opcional: muestra la jugada de estrategia básica
- [x] Tests y simulación de RTP (estrategia básica: ~99,6 % en 4 millones de manos)
- [x] Probarlo en el móvil real (v0.2.0)

Reglas de la casa (`lib/games/blackjack/blackjack_session.dart`): 6 barajas, se baraja
de nuevo cuando queda 1/4 del sabot, el crupier se planta en todos los 17 y mira si tiene
blackjack, el blackjack paga 3:2 (redondeado hacia abajo), seguro 2:1, doblar solo con
las 2 primeras cartas (también tras dividir), una sola división de cartas del mismo valor
(K-K sí, K-Q no; los ases divididos pueden seguir pidiendo y un 21 tras dividir no es
blackjack), sin rendición y sin regla "Charlie". Apuesta mínima: 10 fichas.

## Fase 2: Tragaperras

- [x] Máquina de 3 rodillos y 1 línea, y máquina de 5×3 con 5 líneas (se cambia en la propia pantalla)
- [x] Rodillos con desplazamiento vertical a píxel entero (frenan justo en la posición sorteada)
- [x] Tabla de pagos y RTP objetivo **documentado** (≈95 %)
- [x] Sin trucos de *casi gana* forzados
- [x] Símbolos pixel con temática Bakuto (sake, abanico, farolillo, koi, daruma y sello dorado 博)
- [x] Probarlo en el móvil real

Cómo funcionan (`lib/games/slots/`): cada rodillo es una tira fija de 32 posiciones y en
cada tirada se elige una posición al azar, uniforme y por separado en cada rodillo. Lo que
se ve son esa posición y sus vecinas en la tira; no hay "casi premios" fabricados ni
memoria entre tiradas. Los tests comprueban que lo que se ve es el resultado sorteado.

- **Clásica** (3 rodillos, paga la línea central): RTP exacto 31.100 / 32.768 = **94,9 %**,
  premio en una de cada 3 tiradas (contando "sake en el rodillo 1", que devuelve la apuesta).
- **5 rodillos** (3 filas, 5 líneas, paga 3, 4 o 5 iguales desde la izquierda; las líneas
  se suman): RTP **94,7 %**. La tirada cuesta 5 veces la apuesta por línea.

## Fase 3: Ruleta

- [x] Ruleta europea (37) y americana (38)
- [x] Tapete de apuestas táctil: plenos, caballos, docenas, rojo/negro…
- [x] Rueda con giro en frames pre‑dibujados (no rotar el sprite)
- [x] Historial de números y estadísticas de la sesión

## Fase 4: Vídeo póker y rasca y gana

- [x] Vídeo póker Jacks or Better 9/6 (lógica portada de `murbar/jacks-or-better`, MIT)
- [x] Modo entrenador: indica si el descarte fue óptimo
- [x] Rasca y gana con máscara pixel propia (se borra por bloques de píxeles)

## Fase 5: Texas Hold'em contra bots

- [x] Mesa de 6 jugadores no‑limit con `card_table_engine`
- [x] Bots con personalidades distintas
- [x] Botes laterales, all‑in y showdown animado
- [x] Calculadora de probabilidades opcional (Monte Carlo de `card_table_engine`; no hizo falta el paquete `poker`)
- [x] Ajuste de UI para que la mesa se lea bien en 240×480

## Fase 6: Mesas extra

Se elige según las ganas; no hace falta hacerlas todas.

- [x] Chō‑han (丁半): par o impar con dos dados, el juego clásico de los bakuto
- [x] Baccarat
- [ ] ~~Craps~~ (se eligió el keno; queda como posible mejora)
- [x] Keno (reglas y tabla de pagos propias, con RTP exacto por la hipergeométrica)

## Fase 7: Progresión

- [x] Estadísticas por juego y 20 logros, con aviso y sonido al desbloquearlos
- [x] Rangos de bakuto (de novato a oyabun) según las partidas jugadas, **no** según el dinero

## Fase 8: Pulido y lanzamiento en GitHub

- [x] Icono adaptativo pixel: los dados del chō-han en perspectiva, también temático (`tool/icono_app.py`)
- [x] Música de fondo propia en bucle, con ajuste MÚSICA (`tool/musica.py`)
- [x] Acerca de: versión, enlace a las descargas y notas de cada versión
- [x] Pantalla de carga y transiciones (pantalla de carga nocturna con los dados y fundido tramado entre pantallas)
- [x] Pruebas en varios tamaños de pantalla y en móviles modestos (capturas de 480×800 a 1440×3200 y textos cacheados para gastar menos)
- [x] Página del repo: capturas, banner animado e instrucciones de instalación (sin GIF: el banner SVG animado hace ese papel)
- [x] Notas de versión claras en cada release
- [x] Versión 1.0.0 publicada en GitHub Releases

## Mejoras futuras (después de la v1)

Fuera del plan de la 1.0; ideas para más adelante.

- Online con Supabase: cuenta, copia del saldo en la nube y rankings. Nada de lo
  online permitiría comprar ni transferir fichas.
- Craps (referencia de reglas: `Guarrdon/craps`, MIT).

---

## Reglas que no se rompen

1. Las fichas **nunca** se venden ni se canjean por nada de valor.
2. Nada de código GPL/AGPL ni de repos sin licencia: solo se **leen** como referencia.
3. Todo asset de terceros se registra en `CREDITS.md` con su licencia.
4. Las probabilidades y los RTP son honestos y están documentados.
