import 'dart:math';

import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:bakuto/games/slots/slot_machine.dart';
import 'package:bakuto/games/slots/video_slot.dart';
import 'package:flutter_test/flutter_test.dart';

/// Busca en la tira del rodillo [reel] una posición cuya fila [row] sea [s].
int stopFor(int reel, int row, SlotSymbol s) {
  final strip = VideoSlotMachine.strips[reel];
  for (var stop = 0; stop < strip.length; stop++) {
    if (VideoSlotMachine.symbolAt(
          List.generate(5, (i) => i == reel ? stop : 0),
          reel,
          row,
        ) ==
        s) {
      return stop;
    }
  }
  throw StateError('no hay $s');
}

void main() {
  test('5 tiras de 32 con el reparto anunciado', () {
    const expected = {
      SlotSymbol.sake: 9,
      SlotSymbol.abanico: 8,
      SlotSymbol.farolillo: 6,
      SlotSymbol.koi: 5,
      SlotSymbol.daruma: 3,
      SlotSymbol.haku: 1,
    };
    expect(VideoSlotMachine.strips.length, 5);
    for (final strip in VideoSlotMachine.strips) {
      expect(strip.length, 32);
      for (final MapEntry(key: sym, value: n) in expected.entries) {
        expect(strip.where((x) => x == sym).length, n);
      }
      for (var i = 0; i < 32; i++) {
        expect(strip[i], isNot(strip[(i + 1) % 32]));
      }
    }
  });

  test('una línea paga los iguales seguidos desde la izquierda', () {
    // Cinco kois en la línea central.
    final stops = [for (var r = 0; r < 5; r++) stopFor(r, 1, SlotSymbol.koi)];
    final wins = VideoSlotMachine.evaluate(stops, 10);
    final center = wins.singleWhere((w) => w.line == 0);
    expect(center.symbol, SlotSymbol.koi);
    expect(center.count, 5);
    expect(center.amount, 300 * 10);

    // Tres darumas en la fila de arriba y el cuarto rodillo distinto.
    final top = [
      for (var r = 0; r < 3; r++) stopFor(r, 0, SlotSymbol.daruma),
      stopFor(3, 0, SlotSymbol.sake),
      stopFor(4, 0, SlotSymbol.sake),
    ];
    final w = VideoSlotMachine.evaluate(top, 2).singleWhere((w) => w.line == 1);
    expect((w.symbol, w.count, w.amount), (SlotSymbol.daruma, 3, 100));
  });

  test('dos iguales o iguales que no empiezan en el rodillo 1 no pagan', () {
    final stops = [
      stopFor(0, 1, SlotSymbol.sake),
      stopFor(1, 1, SlotSymbol.koi),
      stopFor(2, 1, SlotSymbol.koi),
      stopFor(3, 1, SlotSymbol.koi),
      stopFor(4, 1, SlotSymbol.koi),
    ];
    expect(
      VideoSlotMachine.evaluate(stops, 10).where((w) => w.line == 0),
      isEmpty,
    );
  });

  test('RTP teórico ≈ 94,7 %', () {
    expect(VideoSlotMachine.theoreticalRtp(), closeTo(0.947, 0.002));
  });

  test('la simulación coincide con el RTP teórico (1.000.000 de tiradas)', () {
    final wallet = Wallet(MemoryStore());
    final m = VideoSlotMachine(wallet, random: Random(11));
    var bet = 0;
    var won = 0;
    for (var i = 0; i < 1000000; i++) {
      if (wallet.balance < 100) wallet.credit(10000000);
      final r = m.spin(2)!;
      bet += r.bet;
      won += r.win;
    }
    expect(won / bet, closeTo(VideoSlotMachine.theoreticalRtp(), 0.015));
  });

  test('la tirada cuesta 5 líneas y el premio va al monedero', () {
    final wallet = Wallet(MemoryStore());
    final r = VideoSlotMachine(wallet, random: Random(2)).spin(20)!;
    expect(r.bet, 100);
    expect(wallet.balance, 1000 - 100 + r.win);
    expect(VideoSlotMachine(wallet).spin(1000), isNull);
  });
}
