import 'dart:math';

import '../../core/wallet.dart';
import '../slots/slot_machine.dart' show SlotSymbol;

/// Un premio posible del boleto: tres [symbol] iguales pagan [multiplier]
/// veces el precio. [weight] es su probabilidad sobre [ScratchGame.totalWeight].
class ScratchPrize {
  const ScratchPrize(this.symbol, this.multiplier, this.weight);

  final SlotSymbol symbol;
  final int multiplier;
  final int weight;
}

/// Un boleto comprado: nueve casillas y el premio (ya decidido al comprarlo).
class ScratchTicket {
  const ScratchTicket(this.price, this.cells, this.prize);

  final int price;

  /// Las nueve casillas, por filas.
  final List<SlotSymbol> cells;

  /// El premio que toca, o `null` si no toca nada.
  final ScratchPrize? prize;

  int get win => prize == null ? 0 : price * prize!.multiplier;

  /// Casillas del símbolo ganador (vacío si no toca nada).
  List<int> get winningCells => [
    if (prize != null)
      for (var i = 0; i < 9; i++)
        if (cells[i] == prize!.symbol) i,
  ];
}

/// Rasca y gana: como un boleto de verdad, el resultado se decide al
/// comprarlo con una tabla fija; rascar solo lo descubre.
class ScratchGame {
  ScratchGame(this.wallet, {Random? random})
    : _random = random ?? Random.secure();

  static const prices = [10, 20, 50, 100, 200, 500];

  /// Tabla de premios (sobre 100.000 boletos).
  static const prizes = [
    ScratchPrize(SlotSymbol.haku, 500, 4),
    ScratchPrize(SlotSymbol.daruma, 100, 40),
    ScratchPrize(SlotSymbol.koi, 20, 400),
    ScratchPrize(SlotSymbol.farolillo, 5, 3334),
    ScratchPrize(SlotSymbol.abanico, 2, 16667),
    ScratchPrize(SlotSymbol.sake, 1, 25000),
  ];
  static const totalWeight = 100000;

  /// RTP exacto de la tabla: 89.004 / 100.000 = 89,0 %.
  static double theoreticalRtp() =>
      prizes.fold(0, (a, p) => a + p.multiplier * p.weight) / totalWeight;

  /// Probabilidad de que un boleto tenga premio (~45 %).
  static double winChance() =>
      prizes.fold(0, (a, p) => a + p.weight) / totalWeight;

  final Wallet wallet;
  final Random _random;

  /// Compra un boleto: cobra el precio y paga el premio en el acto (rascar
  /// solo lo enseña). `null` si no alcanza el saldo.
  ScratchTicket? buy(int price) {
    if (!prices.contains(price) || !wallet.tryBet(price)) return null;
    final ticket = draw(price);
    wallet.credit(ticket.win);
    return ticket;
  }

  /// Sortea un boleto sin tocar el monedero.
  ScratchTicket draw(int price) {
    var roll = _random.nextInt(totalWeight);
    ScratchPrize? prize;
    for (final p in prizes) {
      if (roll < p.weight) {
        prize = p;
        break;
      }
      roll -= p.weight;
    }
    return ScratchTicket(price, _layout(prize?.symbol), prize);
  }

  /// Reparte los símbolos: el ganador (si hay) tres veces y el resto como
  /// mucho dos veces cada uno, para que no haya otro trío.
  List<SlotSymbol> _layout(SlotSymbol? winner) {
    final cells = <SlotSymbol>[
      if (winner != null) ...[winner, winner, winner],
    ];
    final pool = [
      for (final s in SlotSymbol.values)
        if (s != winner) ...[s, s],
    ]..shuffle(_random);
    cells.addAll(pool.take(9 - cells.length));
    cells.shuffle(_random);
    return List.unmodifiable(cells);
  }
}
