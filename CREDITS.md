# Créditos y licencias

El código y el arte propios de Bakuto están bajo la PolyForm Strict License 1.0.0 (`LICENSE.md`).
Los recursos de terceros de esta lista conservan su propia licencia.

Todo recurso de terceros que entre en el juego se registra aquí, con su licencia.
Mantener sincronizado con la pantalla de créditos (`lib/game/scenes/credits_scene.dart`).

## Fuentes

| Recurso | Autor | Licencia | Archivo |
|---|---|---|---|
| Silkscreen | Jason Kottke | SIL Open Font License 1.1 | `assets/fonts/OFL-Silkscreen.txt` |
| DotGothic16 | Fontworks | SIL Open Font License 1.1 | `assets/fonts/OFL-DotGothic16.txt` |

## Sonido

| Recurso | Autor | Licencia | Archivo |
|---|---|---|---|
| Casino Audio 1.1 | Kenney (kenney.nl) | CC0 1.0 | `assets/audio/kenney_casino/License.txt` |
| Impact Sounds, RPG Audio | Kenney (kenney.nl) | CC0 1.0 | `assets/audio/libres/LICENCIAS.md` |
| Oculus Audio Pack 01 | Oculus VR, LLC | CC BY 4.0 | `assets/audio/libres/LICENCIAS.md` |

Crédito del Oculus Audio Pack, como pide su licencia: "Oculus Audio Pack 01" by
Oculus VR, LLC (https://developers.meta.com/vr/downloads/package/oculus-audio-pack-1/),
licensed under CC BY 4.0. Files renamed to the UCS naming convention; OGG previews
transcoded from the original WAVs. En Bakuto se usan recortados y normalizados
(`tool/sonidos_libres.py`): premios, monedas, logros, rangos, palanca y aviso de turno.

La música de fondo (`assets/audio/musica/garito.ogg`) es una composición propia del
proyecto, sintetizada con `tool/musica.py`; no usa muestras ni melodías de terceros.

Los efectos de `assets/audio/efectos/` (bola de la ruleta, rodillos y
campanillas de la tragaperras, rascar, bolas y aciertos del keno y reparto del
baccarat) también son propios, sintetizados con `tool/efectos.py`.

## Código

| Recurso | Licencia |
|---|---|
| Flutter | BSD-3-Clause |
| Flame | MIT |
| shared_preferences | BSD-3-Clause |
| flame_audio (audioplayers) | MIT |
| card_table_engine (reglas del blackjack y del hold'em, bots y cálculo de probabilidades), de abdiCobos | MIT |
| url_launcher (abrir la página de versiones) | BSD-3-Clause |
| jacks-or-better, de Joel Bartlett (murbar): evaluación de manos y analizador exacto del vídeo póker, portados a Dart en `lib/games/video_poker/` | MIT |

## Arte

El arte pixel actual (farolillos, cartel de neón, fichas, naipes, tapete, símbolos de la tragaperras, rueda y tapete de la ruleta, cartas grandes del vídeo póker, boleto de rasca y gana, mesa de hold'em, cubilete y dados del chō-han, mesa de baccarat, tablero y bolas del keno, puestos animados del vestíbulo, icono de los dados, fondos) está dibujado por código en el propio proyecto.
