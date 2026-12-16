<div align="center">

<img src="docs/readme/banner.svg" alt="Bakuto: el garito nocturno de pixel art. Casino simulado, sin dinero real." width="100%">

<br>

<a href="https://github.com/darkhmdda/bakuto/releases"><img src="https://img.shields.io/github/v/release/darkhmdda/bakuto?include_prereleases&style=for-the-badge&label=DESCARGAR%20APK&logo=android&logoColor=white&color=C8283A&labelColor=0B0A14" alt="Descargar el APK"></a>

<a href="LICENSE.md"><img src="https://img.shields.io/badge/licencia-PolyForm%20Strict%201.0.0-4A2C22?style=flat-square&labelColor=0B0A14" alt="Licencia PolyForm Strict 1.0.0"></a>
<img src="https://img.shields.io/badge/Flutter-3.50-4FE3FF?style=flat-square&logo=flutter&logoColor=4FE3FF&labelColor=0B0A14" alt="Flutter 3.50">
<img src="https://img.shields.io/badge/Flame-1.38-E8B23A?style=flat-square&labelColor=0B0A14" alt="Flame 1.38">
<img src="https://img.shields.io/badge/Android-APK-FF4FA3?style=flat-square&logo=android&logoColor=FF4FA3&labelColor=0B0A14" alt="Android">
<img src="https://img.shields.io/badge/%2B18-sin%20dinero%20real-FF6B4A?style=flat-square&labelColor=0B0A14" alt="Para mayores de 18, sin dinero real">

**Bakuto** (博徒) es un casino **simulado** para Android ambientado en un garito japonés nocturno, dibujado entero en **pixel art**: farolillos de papel, letreros de neón y fichas doradas. Se juega con fichas virtuales que **no se compran ni se canjean**. Solo para pasar el rato.

<br>

<img src="docs/readme/vitrina.webp" alt="Tres pantallas de Bakuto en teléfonos: el aviso inicial, el vestíbulo del garito y los ajustes" width="100%">

</div>

<img src="docs/readme/separador.svg" alt="" width="100%">

## ✨ Lo que lo hace especial

<table>
<tr>
<td width="50%" valign="top">

### 🏮 Un garito con alma
Cielo nocturno con estrellas que parpadean, farolillos rojos que laten y un cartel de neón **博徒** que de vez en cuando falla, como los de verdad.

</td>
<td width="50%" valign="top">

### 🔍 Pixel art nítido en cualquier móvil
Cada píxel del juego ocupa un bloque exacto de 3×3, 4×4 o 6×6 píxeles de tu pantalla. Nada de imágenes estiradas, y el escenario crece para llenar la pantalla entera.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🪙 Fichas que nunca se acaban
Empiezas con 1.000 fichas. Si bajas de esa cifra, una vez al día puedes recargar gratis hasta volver a 1.000. Tu saldo se guarda en el móvil.

</td>
<td width="50%" valign="top">

### 🎲 Honesto de principio a fin
Sin dinero real, sin compras, sin anuncios. Un aviso claro para mayores de 18 la primera vez que lo abres, siempre a mano desde Ajustes.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### 🔊 Suena a casino
Clic de ficha en cada botón y un montón de fichas al recargar, con efectos de sonido libres. Vibración suave al pulsar. Se apagan desde Ajustes.

</td>
<td width="50%" valign="top">

### 📴 Sin conexión
La versión publicada no pide permiso de Internet: todo ocurre en tu móvil, sin cuentas ni registros.

</td>
</tr>
</table>

<div align="center">
<br>
<img src="docs/readme/nitidez.webp" alt="El mismo vestíbulo en pantallas de 720, 1080 y 1440 píxeles de ancho, con una lupa que muestra los bloques de píxeles del cartel" width="100%">
</div>

<img src="docs/readme/separador.svg" alt="" width="100%">

## 🎰 Las mesas del garito

Bakuto se construye por fases: cada una termina con algo jugable en el móvil.
El plan completo está en la [hoja de ruta](docs/ROADMAP.md).

| Mesa | Qué se podrá hacer | Estado |
|---|---|:---:|
| 🏮 **Vestíbulo** | Saldo, recarga diaria, ajustes, aviso y créditos | ✅ Disponible |
| 🃏 **Blackjack** | Pedir, plantarse, doblar, dividir y seguro, con modo consejo | 🛠️ Fase 1 |
| 🍒 **Tragaperras** | Rodillos pixel con símbolos del garito y pagos documentados | ⏳ Fase 2 |
| 🎡 **Ruleta** | Europea y americana, con tapete táctil | ⏳ Fase 3 |
| 🂡 **Vídeo póker** | Jacks or Better con modo entrenador | ⏳ Fase 4 |
| 🎟️ **Rasca y gana** | Se rasca por bloques de píxeles | ⏳ Fase 4 |
| ♠️ **Texas Hold'em** | Mesa contra rivales controlados por el juego | ⏳ Fase 5 |
| 🎲 **Chō‑han** | Par o impar con dos dados, el juego clásico de los bakuto | ⏳ Fase 6 |

<details>
<summary><b>📋 Todas las funciones de la versión actual</b></summary>

<br>

**Juego**
- Vestíbulo con las puertas de las siete mesas (marcadas como *PRONTO* hasta que estén listas)
- Monedero compartido por todos los juegos: 1.000 fichas al empezar
- Recarga diaria gratuita hasta 1.000 fichas, solo si estás por debajo y una vez al día
- El saldo, los ajustes y el aviso aceptado se guardan en el móvil

**Aviso y transparencia**
- Aviso obligatorio la primera vez: juego simulado, fichas sin valor, solo mayores de 18
- El aviso se puede volver a leer desde Ajustes
- Pantalla de créditos y licencias de fuentes y sonidos

**Pantalla**
- Pixel art con escalado entero: ×3 en pantallas de 720 de ancho, ×4 en 1080 y ×6 en 1440
- El escenario se amplía para llenar la pantalla; lo importante siempre queda centrado
- Pantalla completa en vertical
- Animaciones: estrellas, farolillos y cartel de neón con parpadeo

**Sonido y tacto**
- Efectos de fichas al pulsar botones y al recargar
- Vibración suave al pulsar
- Sonido y vibración se activan o desactivan en Ajustes

**Android**
- El botón *Atrás* vuelve a la pantalla anterior; en el vestíbulo cierra el juego
- La versión instalada se muestra en Ajustes
- Cada versión nueva se instala encima de la anterior y conserva el saldo

</details>

<img src="docs/readme/separador.svg" alt="" width="100%">

## 📲 Instalar

<table>
<tr>
<td width="33%" valign="top" align="center">

### 1 · Descarga
Abre las [**Releases**](https://github.com/darkhmdda/bakuto/releases) desde el móvil y descarga el archivo **`.apk`** de la última versión.

</td>
<td width="33%" valign="top" align="center">

### 2 · Permite
Ábrelo. Si Android lo pide, permite **instalar apps de origen desconocido** para tu navegador o gestor de archivos.

</td>
<td width="33%" valign="top" align="center">

### 3 · Juega
Acepta el aviso y entra al garito. Para actualizar, instala la versión nueva **encima**: tus fichas se conservan.

</td>
</tr>
</table>

<details>
<summary><b>🛠️ Desarrollo</b></summary>

<br>

**Requisitos:** Flutter 3.50 (Dart 3.14) y, para probar en el móvil, Android SDK o un dispositivo con depuración USB.

```bash
flutter pub get
flutter run                 # en un móvil o emulador
flutter analyze             # revisión estática
flutter test                # tests del monedero, el escalado y los sonidos
flutter test tool/screenshot_test.dart   # capturas de todas las pantallas en build/screenshots/
```

**Estructura**

```
lib/
├─ core/        lógica sin interfaz: monedero, ajustes, escalado pixel, sonido
└─ game/
   ├─ scenes/   aviso, vestíbulo, ajustes y créditos
   └─ ui/       botón pixel, contador de fichas, fondo nocturno
```

**Compilaciones automáticas** (GitHub Actions)
- Cada push a `main` revisa el código, pasa los tests y deja un APK de prueba en *Artifacts* durante 3 días.
- **Actions → Android APK → Run workflow** con una versión (por ejemplo `0.2.0`) publica una Release con el APK firmado.
- Una tarea diaria borra los APK de prueba antiguos.

Los detalles de la firma y las versiones están en [docs/RELEASES.md](docs/RELEASES.md).
Las imágenes de este README se generan con los scripts de [docs/readme/herramientas](docs/readme/herramientas).

</details>

<img src="docs/readme/separador.svg" alt="" width="100%">

## 🎨 Identidad visual

<p align="center">
<img src="docs/readme/logo.svg" alt="Logo de Bakuto: farolillo rojo de papel con un dado en el centro" width="128">
</p>

**El logo** es un *chōchin*, el farolillo de papel que cuelga en la puerta de los locales japoneses, con un dado en el centro: el garito y el azar en un solo icono de 32×32 píxeles.

**La tipografía** del juego es *Silkscreen* para los textos y *DotGothic16* para los kanji, las dos de licencia libre.

<img src="docs/readme/paleta.svg" alt="Paleta de colores: noche #0B0A14, farolillo #C8283A, neón rosa #FF4FA3, neón cian #4FE3FF, oro #E8B23A, papel #F2E6CF, tapete #17563F y madera #4A2C22" width="100%">

<img src="docs/readme/separador.svg" alt="" width="100%">

## 📜 Licencia

Copyright © 2026 darkhmdda. El código y el arte propios de Bakuto se publican bajo la [**PolyForm Strict License 1.0.0**](LICENSE.md).

En resumen (el texto que vale es el de la licencia):

| ✅ Puedes | 🚫 No puedes |
|---|---|
| Descargar Bakuto y jugar para uso personal y sin fines comerciales | Modificarlo ni crear obras derivadas |
| Leer el código y aprender de él | Redistribuirlo, subirlo a otras tiendas o compartir copias |
| Instalar las actualizaciones que se publiquen aquí | Usarlo con fines comerciales |

Los recursos de terceros conservan sus propias licencias libres; la lista completa está en [CREDITS.md](CREDITS.md):

| Recurso | Licencia |
|---|---|
| Fuentes Silkscreen y DotGothic16 | SIL Open Font License 1.1 |
| Efectos de sonido *Casino Audio* (Kenney) | CC0 (dominio público) |
| Flutter · Flame · shared_preferences · flame_audio | BSD‑3 · MIT · BSD‑3 · MIT |

<br>

<div align="center">

<img src="docs/readme/logo.svg" alt="" width="48">

**Bakuto** · *La casa siempre enciende los farolillos.*

<sub>Las capturas usan un saldo de demostración (12.450 fichas) inventado para la ocasión.</sub>

</div>
