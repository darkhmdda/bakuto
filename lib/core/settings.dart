import 'package:flutter/foundation.dart';

import 'storage.dart';

/// Preferencias del jugador.
class Settings extends ChangeNotifier {
  Settings(this._store);

  static const _kSound = 'settings.sound';
  static const _kVibration = 'settings.vibration';
  static const _kMusic = 'settings.music';
  static const _kDisclaimer = 'settings.disclaimerAccepted';
  static const _kBlackjackAdvice = 'settings.blackjackAdvice';
  static const _kPokerTrainer = 'settings.pokerTrainer';
  static const _kHoldemCalc = 'settings.holdemCalc';

  final KeyValueStore _store;

  bool get sound => _store.getBool(_kSound) ?? true;
  set sound(bool value) => _write(_kSound, value);

  /// Música de fondo (aparte de los efectos de sonido).
  bool get music => _store.getBool(_kMusic) ?? true;
  set music(bool value) => _write(_kMusic, value);

  bool get vibration => _store.getBool(_kVibration) ?? true;
  set vibration(bool value) => _write(_kVibration, value);

  /// El aviso "sin dinero real / +18" se muestra hasta que se acepta.
  bool get disclaimerAccepted => _store.getBool(_kDisclaimer) ?? false;
  set disclaimerAccepted(bool value) => _write(_kDisclaimer, value);

  /// Modo consejo del blackjack: sugiere la jugada de la estrategia básica.
  bool get blackjackAdvice => _store.getBool(_kBlackjackAdvice) ?? false;
  set blackjackAdvice(bool value) => _write(_kBlackjackAdvice, value);

  /// Modo entrenador del vídeo póker: avisa si el descarte no era el óptimo.
  bool get pokerTrainer => _store.getBool(_kPokerTrainer) ?? false;
  set pokerTrainer(bool value) => _write(_kPokerTrainer, value);

  /// Calculadora de probabilidades del Texas Hold'em.
  bool get holdemCalc => _store.getBool(_kHoldemCalc) ?? false;
  set holdemCalc(bool value) => _write(_kHoldemCalc, value);

  void _write(String key, bool value) {
    _store.setBool(key, value);
    notifyListeners();
  }
}
