import 'dart:math';

import '../../core/wallet.dart';

/// Ruleta europea (un cero, 37 casillas) o americana (0 y 00, 38 casillas).
enum RouletteVariant {
  european('EUROPEA', 37),
  american('AMERICANA', 38);

  const RouletteVariant(this.label, this.pockets);

  final String label;

  /// Casillas de la rueda.
  final int pockets;

  /// Orden de las casillas en la rueda, en el sentido de las agujas del reloj.
  List<int> get wheel => this == european ? _europeanWheel : _americanWheel;
}

/// El doble cero se guarda como 37.
const int kDoubleZero = 37;

const List<int> _europeanWheel = [
  0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, //
  5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26,
];

const List<int> _americanWheel = [
  0, 28, 9, 26, 30, 11, 7, 20, 32, 17, 5, 22, 34, 15, 3, 24, 36, 13, 1, //
  kDoubleZero, 27, 10, 25, 29, 12, 8, 19, 31, 18, 6, 21, 33, 16, 4, 23, 35,
  14, 2,
];

const Set<int> _reds = {
  1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36, //
};

bool isRed(int n) => _reds.contains(n);
bool isGreen(int n) => n == 0 || n == kDoubleZero;
String pocketLabel(int n) => n == kDoubleZero ? '00' : '$n';

/// Una apuesta posible del tapete: los números que cubre y su pago.
class RouletteBet {
  const RouletteBet(this.id, this.label, this.numbers);

  final String id;
  final String label;
  final Set<int> numbers;

  /// Paga "N a 1": 35 (pleno), 17 (caballo), 11 (transversal), 8 (cuadro),
  /// 5 (seisena), 2 (docena o columna), 1 (rojo/negro, par/impar, falta/pasa).
  /// Es el pago justo de una rueda de 36 números: el cero es la ventaja.
  int get payout => 36 ~/ numbers.length - 1;

  bool wins(int pocket) => numbers.contains(pocket);

  @override
  String toString() => id;
}

/// Todas las apuestas permitidas en el tapete de [variant].
List<RouletteBet> legalBets(RouletteVariant variant) {
  final bets = <RouletteBet>[];
  void add(String id, String label, Iterable<int> n) =>
      bets.add(RouletteBet(id, label, n.toSet()));

  final american = variant == RouletteVariant.american;
  final zeros = american ? [0, kDoubleZero] : [0];

  // Plenos.
  for (final n in [...zeros, for (var i = 1; i <= 36; i++) i]) {
    add('pleno:$n', 'PLENO ${pocketLabel(n)}', [n]);
  }
  // Caballos (dos números vecinos en el tapete).
  for (var n = 1; n <= 36; n++) {
    if (n % 3 != 0) {
      add('caballo:$n-${n + 1}', 'CABALLO $n-${n + 1}', [n, n + 1]);
    }
    if (n <= 33) {
      add('caballo:$n-${n + 3}', 'CABALLO $n-${n + 3}', [n, n + 3]);
    }
  }
  final zeroSplits = american
      ? [
          [0, 1], [0, 2], [kDoubleZero, 2], [kDoubleZero, 3], //
          [0, kDoubleZero],
        ]
      : [
          [0, 1], [0, 2], [0, 3], //
        ];
  for (final s in zeroSplits) {
    final l = s.map(pocketLabel).join('-');
    add('caballo:$l', 'CABALLO $l', s);
  }
  // Transversales (una fila de 3) y tríos con el cero.
  for (var r = 0; r < 12; r++) {
    final a = 3 * r + 1;
    add('calle:$a', 'TRANSVERSAL $a-${a + 2}', [a, a + 1, a + 2]);
  }
  final trios = american
      ? [
          [0, 1, 2], [kDoubleZero, 2, 3], //
        ]
      : [
          [0, 1, 2], [0, 2, 3], //
        ];
  for (final t in trios) {
    final l = t.map(pocketLabel).join('-');
    add('trio:$l', 'TRÍO $l', t);
  }
  // Cuadros (4 números en esquina).
  for (var n = 1; n <= 32; n++) {
    if (n % 3 == 0) continue;
    add('cuadro:$n', 'CUADRO $n-${n + 4}', [n, n + 1, n + 3, n + 4]);
  }
  if (!american) add('cuadro:0', 'CUADRO 0-3', [0, 1, 2, 3]);
  // Seisenas (dos filas).
  for (var r = 0; r < 11; r++) {
    final a = 3 * r + 1;
    add('seisena:$a', 'SEISENA $a-${a + 5}', [
      for (var i = 0; i < 6; i++) a + i,
    ]);
  }
  // Docenas y columnas.
  for (var d = 0; d < 3; d++) {
    add('docena:${d + 1}', '${d + 1}ª DOCENA', [
      for (var i = 1; i <= 12; i++) 12 * d + i,
    ]);
    add('columna:${d + 1}', '${d + 1}ª COLUMNA', [
      for (var i = 0; i < 12; i++) 3 * i + d + 1,
    ]);
  }
  // Suertes sencillas.
  final all = [for (var i = 1; i <= 36; i++) i];
  add('falta', '1-18', all.where((n) => n <= 18));
  add('pasa', '19-36', all.where((n) => n >= 19));
  add('par', 'PAR', all.where((n) => n.isEven));
  add('impar', 'IMPAR', all.where((n) => n.isOdd));
  add('rojo', 'ROJO', all.where(isRed));
  add('negro', 'NEGRO', all.where((n) => !isRed(n)));
  return bets;
}

/// Resultado de una tirada.
class RouletteSpin {
  const RouletteSpin(this.pocket, this.wagered, this.returned, this.winners);

  final int pocket;
  final int wagered;

  /// Lo devuelto: cada apuesta ganadora cobra su pago más lo apostado.
  final int returned;
  final List<RouletteBet> winners;

  int get net => returned - wagered;
}

/// Una mesa de ruleta conectada al [Wallet]. Las fichas salen del monedero al
/// ponerlas en el tapete y vuelven si se retiran antes de girar.
class RouletteTable {
  RouletteTable(
    this.wallet, {
    this.variant = RouletteVariant.european,
    Random? random,
  }) : _random = random ?? Random.secure(),
       bets = {for (final b in legalBets(variant)) b.id: b};

  final Wallet wallet;
  final RouletteVariant variant;
  final Random _random;

  /// Apuestas permitidas, por id.
  final Map<String, RouletteBet> bets;

  /// Fichas en el tapete por apuesta (ronda actual).
  final Map<String, int> stakes = {};
  final List<(String, int)> _placed = [];
  Map<String, int> _lastStakes = const {};

  /// Resultados de la sesión, del más viejo al más nuevo.
  final List<int> history = [];

  /// Los últimos [n] resultados, del más nuevo al más viejo.
  List<int> recent(int n) => history.reversed.take(n).toList();
  int sessionNet = 0;

  int get totalStake => stakes.values.fold(0, (a, b) => a + b);
  bool get canRepeat => stakes.isEmpty && _lastStakes.isNotEmpty;

  /// Pone [amount] fichas en la apuesta [id]. `false` si no alcanza el saldo.
  bool place(String id, int amount) {
    if (!bets.containsKey(id)) throw ArgumentError.value(id, 'id');
    if (amount <= 0 || !wallet.tryBet(amount)) return false;
    stakes[id] = (stakes[id] ?? 0) + amount;
    _placed.add((id, amount));
    return true;
  }

  /// Quita la última ficha puesta y la devuelve al monedero.
  bool undo() {
    if (_placed.isEmpty) return false;
    final (id, amount) = _placed.removeLast();
    final left = stakes[id]! - amount;
    if (left == 0) {
      stakes.remove(id);
    } else {
      stakes[id] = left;
    }
    wallet.credit(amount);
    return true;
  }

  /// Retira todas las fichas del tapete.
  void clear() {
    while (undo()) {}
  }

  /// Vuelve a poner las apuestas de la tirada anterior (si alcanza el saldo).
  bool repeat() {
    if (!canRepeat) return false;
    final total = _lastStakes.values.fold(0, (a, b) => a + b);
    if (!wallet.canAfford(total)) return false;
    for (final MapEntry(key: id, value: amount) in _lastStakes.entries) {
      place(id, amount);
    }
    return true;
  }

  /// Gira la rueda: cada casilla tiene la misma probabilidad. Paga lo ganado,
  /// guarda el número en el historial y deja el tapete vacío.
  RouletteSpin? spin() {
    if (stakes.isEmpty) return null;
    final pocket = variant.wheel[_random.nextInt(variant.pockets)];
    return settle(pocket);
  }

  /// Liquida las apuestas contra [pocket] (separado de [spin] para los tests).
  RouletteSpin settle(int pocket) {
    final wagered = totalStake;
    var returned = 0;
    final winners = <RouletteBet>[];
    for (final MapEntry(key: id, value: amount) in stakes.entries) {
      final bet = bets[id]!;
      if (bet.wins(pocket)) {
        returned += amount * (bet.payout + 1);
        winners.add(bet);
      }
    }
    wallet.credit(returned);
    _lastStakes = Map.of(stakes);
    stakes.clear();
    _placed.clear();
    history.add(pocket);
    sessionNet += returned - wagered;
    return RouletteSpin(pocket, wagered, returned, winners);
  }

  /// RTP teórico de una apuesta: lo mismo para todas en cada variante
  /// (36/37 = 97,3 % en la europea, 36/38 = 94,7 % en la americana).
  double rtpOf(RouletteBet bet) =>
      bet.numbers.length * (bet.payout + 1) / variant.pockets;
}

/// Estadísticas de la sesión a partir del historial.
class RouletteStats {
  RouletteStats(List<int> history)
    : spins = history.length,
      red = history.where(isRed).length,
      zero = history.where(isGreen).length,
      even = history.where((n) => !isGreen(n) && n.isEven).length,
      low = history.where((n) => !isGreen(n) && n <= 18).length,
      counts = _count(history);

  final int spins;
  final int red;
  final int zero;
  final int even;
  final int low;
  final Map<int, int> counts;

  int get black => spins - red - zero;
  int get odd => spins - even - zero;
  int get high => spins - low - zero;

  /// Los números que más han salido (como mucho [n], con al menos 2 veces).
  List<int> hot([int n = 3]) {
    final e = counts.entries.where((e) => e.value >= 2).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final x in e.take(n)) x.key];
  }

  static Map<int, int> _count(List<int> h) {
    final m = <int, int>{};
    for (final n in h) {
      m[n] = (m[n] ?? 0) + 1;
    }
    return m;
  }
}
