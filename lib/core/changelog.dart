/// Notas de cada versión, de la más nueva a la más vieja. Se ven en
/// Ajustes → Acerca de. Al publicar una versión, añadirla aquí arriba (un test
/// comprueba que la primera coincide con la versión de pubspec.yaml).
///
/// Texto en mayúsculas: la fuente pixel del juego solo tiene mayúsculas.
class ReleaseNote {
  const ReleaseNote(this.version, this.title, this.date, this.items);

  final String version;
  final String title;
  final String date;
  final List<String> items;
}

const List<ReleaseNote> kChangelog = [
  ReleaseNote('0.4.1', 'ARREGLOS DE SONIDO', 'DIC 2026', [
    'ARREGLADO: AL PONER MUCHAS FICHAS SEGUIDAS, LOS SONIDOS SE AMONTONABAN Y SEGUÍAN SONANDO DESPUÉS.',
    'ARREGLADO: EN LA RULETA LA FICHA TARDABA EN APARECER; AHORA SALE AL TOCAR EL TAPETE.',
  ]),
  ReleaseNote('0.4.0', 'RULETA', 'DIC 2026', [
    'NUEVO: RULETA EUROPEA (UN CERO, RTP 97,3 %) Y AMERICANA (CERO Y DOBLE CERO, RTP 94,7 %).',
    'TAPETE TÁCTIL: PLENOS, CABALLOS, TRANSVERSALES, CUADROS, SEISENAS, DOCENAS, COLUMNAS Y SUERTES SENCILLAS. TOCA ENTRE CASILLAS PARA APOSTAR A VARIOS NÚMEROS.',
    'RUEDA PIXEL CON BOLA. TOCA PARA VER ANTES EL RESULTADO.',
    'HISTORIAL DE LOS ÚLTIMOS NÚMEROS Y ESTADÍSTICAS DE LA SESIÓN EN INFO.',
    'MEJORA: EL CARTEL DE NEÓN DEL VESTÍBULO YA NO PARPADEA TANTO, SOLO TITUBEA DE VEZ EN CUANDO.',
    'VERSIONES DE PRUEBA: LA RECARGA DA 100.000 FICHAS CUANTAS VECES HAGA FALTA. DESDE LA 1.0 VOLVERÁ A SER UNA VEZ AL DÍA.',
    'MEJORA: LA MÚSICA TERMINA CON UN FINAL QUE SE APAGA POCO A POCO Y VUELVE A ENTRAR SUAVE, SIN CORTE.',
  ]),
  ReleaseNote('0.3.1', 'MÚSICA Y ACERCA DE', 'DIC 2026', [
    'NUEVO: MÚSICA DE FONDO PROPIA. SE ACTIVA O QUITA EN AJUSTES > MÚSICA.',
    'NUEVO: ACERCA DE, CON LAS NOTAS DE CADA VERSIÓN Y UN BOTÓN A LAS DESCARGAS EN GITHUB.',
    'ARREGLADO: EN LA TRAGAPERRAS, PARAR TARDABA EN FRENAR LOS RODILLOS Y UN TOQUE TARDÍO PODÍA LANZAR OTRA TIRADA.',
    'ARREGLADO: EL TEXTO DE LOS CRÉDITOS SE SALÍA DEL PANEL.',
  ]),
  ReleaseNote('0.3.0', 'TRAGAPERRAS', 'DIC 2026', [
    'NUEVO: TRAGAPERRAS CLÁSICA DE 3 RODILLOS (RTP 94,9 %) Y DE 5 RODILLOS CON 5 LÍNEAS (RTP 94,7 %).',
    'SÍMBOLOS PROPIOS: SAKE, ABANICO, FAROLILLO, KOI, DARUMA Y SELLO DORADO.',
    'CADA RODILLO SE SORTEA POR SEPARADO Y LO QUE VES ES LO SORTEADO.',
    'NUEVO: ICONO DE LA APP, EL FAROLILLO PIXEL DEL LOGO.',
  ]),
  ReleaseNote('0.2.0', 'BLACKJACK', 'DIC 2026', [
    'NUEVO: MESA DE BLACKJACK: PEDIR, PLANTARSE, DOBLAR, DIVIDIR Y SEGURO.',
    'BLACKJACK PAGA 3 A 2 Y EL CRUPIER SE PLANTA EN 17.',
    'MODO CONSEJO OPCIONAL CON LA ESTRATEGIA BÁSICA.',
  ]),
  ReleaseNote('0.1.1', 'SONIDO Y PANTALLA COMPLETA', 'DIC 2026', [
    'NUEVO: EFECTOS DE SONIDO DE FICHAS Y CARTAS.',
    'EL JUEGO LLENA TODA LA PANTALLA DEL MÓVIL, SIN BANDAS NEGRAS.',
  ]),
  ReleaseNote('0.1.0', 'EL VESTÍBULO', 'DIC 2026', [
    'PRIMERA VERSIÓN: AVISO +18, VESTÍBULO, MONEDERO CON 1.000 FICHAS Y RECARGA DIARIA.',
    'AJUSTES DE SONIDO Y VIBRACIÓN.',
  ]),
];

/// Página de descargas. Mientras el juego esté en desarrollo las versiones son
/// pre-releases, y GitHub no tiene un enlace "última" que las incluya: la lista
/// de Releases las muestra de la más nueva a la más vieja.
const String kReleasesUrl = 'https://github.com/darkhmdda/bakuto/releases';
