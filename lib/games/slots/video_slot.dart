import 'dart:math';

import '../../core/wallet.dart';
import 'slot_machine.dart';

/// Premio de una línea: [count] símbolos iguales seguidos desde la izquierda.
class LineWin {
  const LineWin(this.line, this.symbol, this.count, this.amount);

  /// Índice en [VideoSlotMachine.lines].
  final int line;
  final SlotSymbol symbol;
  final int count;
  final int amount;
}

/// Resultado de una tirada de la máquina de 5 rodillos.
class VideoSpinResult implements SlotSpin {
  const VideoSpinResult({
    required this.stops,
    required this.lineBet,
    required this.wins,
  });

  @override
  final List<int> stops;
  final int lineBet;
  final List<LineWin> wins;

  @override
  int get bet => lineBet * VideoSlotMachine.lines.length;

  @override
  int get win => wins.fold(0, (n, w) => n + w.amount);
}

/// Tragaperras de 5 rodillos, 3 filas y 5 líneas.
///
/// Igual que la clásica: cada rodillo es una tira fija de 32 posiciones y se
/// elige una al azar, con la misma probabilidad y por separado en cada uno.
/// Cada línea paga 3, 4 o 5 símbolos iguales seguidos desde el primer
/// rodillo; si ganan varias líneas, se suman.
class VideoSlotMachine {
  VideoSlotMachine(this.wallet, {Random? random})
    : _random = random ?? Random.secure();

  final Wallet wallet;
  final Random _random;

  /// Apuesta por línea; la tirada cuesta 5 veces esto (una por línea).
  static const List<int> lineBets = [2, 5, 10, 20, 50, 100];

  /// Fila (0 arriba, 1 centro, 2 abajo) de cada rodillo en cada línea.
  static const List<List<int>> lines = [
    [1, 1, 1, 1, 1],
    [0, 0, 0, 0, 0],
    [2, 2, 2, 2, 2],
    [0, 1, 2, 1, 0],
    [2, 1, 0, 1, 2],
  ];

  /// En cada tira: 9 sake, 8 abanicos, 6 farolillos, 5 kois, 3 darumas y
  /// 1 sello dorado; nunca dos símbolos iguales seguidos.
  static final List<List<SlotSymbol>> strips = [
    for (final s in const [
      'FSFKSAFDKSASAHKASFDASKDASKAFASFS',
      'ASHSASFSKSKFSASFKAFKAKASADSFDADF',
      'FDKASDAFSFSFSKAKDFSASAHFKSASASAK',
      'ASADFDSKSASHASADFAKASAFKFKSFSKSF',
      'FSDKSAFAKASKDAFAFHASDSFSKSASKFAS',
    ])
      SlotMachine.parseStrip(s),
  ];

  /// Veces la apuesta por línea que paga cada símbolo con 3, 4 y 5 seguidos.
  static const Map<SlotSymbol, List<int>> paytable = {
    SlotSymbol.haku: [150, 600, 3000],
    SlotSymbol.daruma: [50, 180, 600],
    SlotSymbol.koi: [25, 90, 300],
    SlotSymbol.farolillo: [15, 60, 180],
    SlotSymbol.abanico: [8, 30, 90],
    SlotSymbol.sake: [6, 18, 60],
  };

  /// Símbolo en la fila [row] del rodillo [reel] cuando su posición es [stop]
  /// (la posición es la fila central).
  static SlotSymbol symbolAt(List<int> stops, int reel, int row) {
    final strip = strips[reel];
    return strip[(stops[reel] + row - 1) % strip.length];
  }

  /// Premios de todas las líneas para unas posiciones dadas.
  static List<LineWin> evaluate(List<int> stops, int lineBet) {
    final wins = <LineWin>[];
    for (var l = 0; l < lines.length; l++) {
      final first = symbolAt(stops, 0, lines[l][0]);
      var count = 1;
      while (count < 5 && symbolAt(stops, count, lines[l][count]) == first) {
        count++;
      }
      if (count >= 3) {
        final mult = paytable[first]![count - 3];
        wins.add(LineWin(l, first, count, mult * lineBet));
      }
    }
    return wins;
  }

  /// Tira con [lineBet] fichas por línea. Devuelve `null` sin cambiar nada si
  /// no alcanza el saldo.
  VideoSpinResult? spin(int lineBet) {
    final total = lineBet * lines.length;
    if (lineBet <= 0 || !wallet.tryBet(total)) return null;
    final stops = [for (final s in strips) _random.nextInt(s.length)];
    final result = VideoSpinResult(
      stops: stops,
      lineBet: lineBet,
      wins: evaluate(stops, lineBet),
    );
    wallet.credit(result.win);
    return result;
  }

  /// RTP teórico exacto. Como cada rodillo se elige uniforme y por separado,
  /// cada línea ve en cada rodillo un símbolo con la frecuencia de la tira:
  /// todas las líneas tienen el mismo RTP, y el de la máquina es ese.
  static double theoreticalRtp() {
    var rtp = 0.0;
    for (final MapEntry(key: s, value: pays) in paytable.entries) {
      final p = [
        for (final strip in strips)
          strip.where((x) => x == s).length / strip.length,
      ];
      for (var k = 3; k <= 5; k++) {
        var prob = 1.0;
        for (var r = 0; r < k; r++) {
          prob *= p[r];
        }
        if (k < 5) prob *= 1 - p[k];
        rtp += prob * pays[k - 3];
      }
    }
    return rtp;
  }
}
