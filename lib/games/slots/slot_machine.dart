import 'dart:math';

import '../../core/wallet.dart';

/// Símbolos de la tragaperras, del más común al más raro. El más raro es un
/// sello dorado con el kanji 博 ("juego", el de Bakuto).
enum SlotSymbol {
  sake('SAKE'),
  abanico('ABANICO'),
  farolillo('FAROLILLO'),
  koi('KOI'),
  daruma('DARUMA'),
  haku('SELLO');

  const SlotSymbol(this.label);

  final String label;
}

/// Una línea de la tabla de pagos: qué hace falta y cuántas veces la apuesta paga.
class SlotPay {
  const SlotPay(this.label, this.multiplier, this.matches);

  final String label;
  final int multiplier;
  final bool Function(List<SlotSymbol> line) matches;
}

/// Lo que la pantalla necesita de cualquier tirada: dónde paran los
/// rodillos (la fila central) y cuánto se gana.
abstract interface class SlotSpin {
  List<int> get stops;
  int get bet;
  int get win;
}

/// Resultado de una tirada.
class SpinResult implements SlotSpin {
  const SpinResult({
    required this.stops,
    required this.line,
    required this.bet,
    required this.pay,
  });

  /// Posición de cada rodillo: índice de su tira que queda en la línea central.
  @override
  final List<int> stops;

  /// Símbolos de la línea central.
  final List<SlotSymbol> line;
  @override
  final int bet;

  /// Premio de la tabla que se cumplió, o `null` si no hay premio.
  final SlotPay? pay;

  @override
  int get win => pay == null ? 0 : bet * pay!.multiplier;
}

/// Tragaperras clásica de 3 rodillos y 1 línea (la central).
///
/// Cada rodillo es una tira fija de 32 posiciones y en cada tirada se elige
/// una posición al azar, con la misma probabilidad para todas y por separado
/// en cada rodillo. Lo que se ve en pantalla son esas posiciones y sus
/// vecinas en la tira: no hay "casi premios" fabricados ni resultados que
/// dependan de tiradas anteriores.
class SlotMachine {
  SlotMachine(this.wallet, {Random? random})
    : _random = random ?? Random.secure();

  final Wallet wallet;
  final Random _random;

  static const List<int> bets = [10, 20, 50, 100, 200, 500];

  /// Tiras de los rodillos. En cada una: 10 sake, 8 abanicos, 6 farolillos,
  /// 4 kois, 3 darumas y 1 sello dorado; nunca dos símbolos iguales seguidos.
  static final List<List<SlotSymbol>> strips = [
    parseStrip('SFHASAFSDKDFSAFSAFKASKSASASFKDSA'),
    parseStrip('SKSFKFKSDSFKASAFASADSASAHSFSAFDA'),
    parseStrip('AHSKSASKFDASAFADSFDAFSFSKSFKASAS'),
  ];

  /// Tira escrita con iniciales: S sake, A abanico, F farolillo, K koi,
  /// D daruma, H sello (博, "haku").
  static List<SlotSymbol> parseStrip(String s) => [
    for (final c in s.split(''))
      switch (c) {
        'S' => SlotSymbol.sake,
        'A' => SlotSymbol.abanico,
        'F' => SlotSymbol.farolillo,
        'K' => SlotSymbol.koi,
        'D' => SlotSymbol.daruma,
        _ => SlotSymbol.haku,
      },
  ];

  static bool Function(List<SlotSymbol>) _three(SlotSymbol s) =>
      (l) => l.every((x) => x == s);

  /// Tabla de pagos, en orden de prioridad: solo cobra la primera que se cumple.
  static final List<SlotPay> paytable = [
    SlotPay('3 × SELLO DORADO', 500, _three(SlotSymbol.haku)),
    SlotPay('3 × DARUMA', 80, _three(SlotSymbol.daruma)),
    SlotPay('3 × KOI', 40, _three(SlotSymbol.koi)),
    SlotPay('3 × FAROLILLO', 20, _three(SlotSymbol.farolillo)),
    SlotPay('3 × ABANICO', 10, _three(SlotSymbol.abanico)),
    SlotPay('3 × SAKE', 5, _three(SlotSymbol.sake)),
    SlotPay(
      'SAKE EN RODILLOS 1 Y 2',
      2,
      (l) => l[0] == SlotSymbol.sake && l[1] == SlotSymbol.sake,
    ),
    SlotPay('SAKE EN EL RODILLO 1', 1, (l) => l[0] == SlotSymbol.sake),
  ];

  static SlotPay? evaluate(List<SlotSymbol> line) {
    for (final p in paytable) {
      if (p.matches(line)) return p;
    }
    return null;
  }

  static List<SlotSymbol> lineAt(List<int> stops) => [
    for (var i = 0; i < 3; i++) strips[i][stops[i] % strips[i].length],
  ];

  /// Tira con [bet] fichas: las cobra, elige las posiciones y paga el premio.
  /// Devuelve `null` (sin cambiar nada) si no alcanza el saldo.
  SpinResult? spin(int bet) {
    if (bet <= 0 || !wallet.tryBet(bet)) return null;
    final stops = [for (final s in strips) _random.nextInt(s.length)];
    final line = lineAt(stops);
    final result = SpinResult(
      stops: stops,
      line: line,
      bet: bet,
      pay: evaluate(line),
    );
    wallet.credit(result.win);
    return result;
  }

  /// RTP teórico exacto: recorre las 32×32×32 combinaciones posibles.
  static double theoreticalRtp() {
    var total = 0;
    var combos = 0;
    for (var a = 0; a < strips[0].length; a++) {
      for (var b = 0; b < strips[1].length; b++) {
        for (var c = 0; c < strips[2].length; c++) {
          total += evaluate(lineAt([a, b, c]))?.multiplier ?? 0;
          combos++;
        }
      }
    }
    return total / combos;
  }
}
