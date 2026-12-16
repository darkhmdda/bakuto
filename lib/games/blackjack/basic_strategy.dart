import 'package:card_table_engine/card_table_engine.dart';

/// Jugadas posibles del jugador.
enum Jugada { pedir, plantarse, doblar, dividir }

/// Estrategia básica para 6 barajas, crupier planta en 17, doblar después de
/// dividir permitido y sin rendición. Es la que usa el modo consejo y la
/// simulación de RTP.
class BasicStrategy {
  const BasicStrategy._();

  /// Mejor jugada para [hand] contra la carta visible [dealerUp].
  /// Si doblar o dividir no están permitidos, devuelve la mejor alternativa.
  static Jugada advise(
    BlackjackHand hand,
    PlayingCard dealerUp, {
    required bool canDouble,
    required bool canSplit,
  }) {
    final up = _upValue(dealerUp);
    final cards = hand.cards;

    if (canSplit && cards.length == 2 && cards[0].value == cards[1].value) {
      if (_splitPair(BlackjackHand.cardValue(cards[0].value), up)) {
        return Jugada.dividir;
      }
    }

    final total = hand.handValue;
    if (hand.isSoft) {
      return switch (_soft(total, up)) {
        _Play.d => canDouble ? Jugada.doblar : Jugada.pedir,
        _Play.ds => canDouble ? Jugada.doblar : Jugada.plantarse,
        _Play.h => Jugada.pedir,
        _Play.s => Jugada.plantarse,
      };
    }
    return switch (_hard(total, up)) {
      _Play.d || _Play.ds => canDouble ? Jugada.doblar : Jugada.pedir,
      _Play.h => Jugada.pedir,
      _Play.s => Jugada.plantarse,
    };
  }

  /// Carta del crupier: 2..10, y el as como 11.
  static int _upValue(PlayingCard c) => BlackjackHand.cardValue(c.value);

  static bool _splitPair(int v, int up) => switch (v) {
    11 || 8 => true,
    2 || 3 || 7 => up <= 7,
    4 => up == 5 || up == 6,
    6 => up <= 6,
    9 => up <= 9 && up != 7,
    _ => false, // 5 y 10 no se dividen
  };

  static _Play _hard(int t, int up) {
    if (t <= 8) return _Play.h;
    if (t == 9) return up >= 3 && up <= 6 ? _Play.d : _Play.h;
    if (t == 10) return up <= 9 ? _Play.d : _Play.h;
    if (t == 11) return up <= 10 ? _Play.d : _Play.h;
    if (t == 12) return up >= 4 && up <= 6 ? _Play.s : _Play.h;
    if (t <= 16) return up <= 6 ? _Play.s : _Play.h;
    return _Play.s;
  }

  static _Play _soft(int t, int up) {
    if (t == 12) return _Play.h; // A-A sin poder dividir
    if (t <= 14) return up == 5 || up == 6 ? _Play.d : _Play.h; // A2, A3
    if (t <= 16) return up >= 4 && up <= 6 ? _Play.d : _Play.h; // A4, A5
    if (t == 17) return up >= 3 && up <= 6 ? _Play.d : _Play.h; // A6
    if (t == 18) {
      if (up >= 3 && up <= 6) return _Play.ds;
      return up <= 8 ? _Play.s : _Play.h;
    }
    return _Play.s; // 19 o más
  }
}

/// h: pedir, s: plantarse, d: doblar (si no, pedir), ds: doblar (si no, plantarse).
enum _Play { h, s, d, ds }
