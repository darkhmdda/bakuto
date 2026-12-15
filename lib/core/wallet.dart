import 'package:flutter/foundation.dart';

import 'storage.dart';

/// Monedero de fichas virtuales, compartido por todos los juegos.
///
/// Las fichas no se compran ni se canjean. Si te quedas corto, una vez al día
/// puedes recargar gratis hasta [dailyRefillTarget].
class Wallet extends ChangeNotifier {
  Wallet(this._store, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _balance = _store.getInt(_kBalance) ?? startingBalance;
  }

  static const int startingBalance = 1000;
  static const int dailyRefillTarget = 1000;

  static const _kBalance = 'wallet.balance';
  static const _kLastRefill = 'wallet.lastRefillDay';

  final KeyValueStore _store;
  final DateTime Function() _clock;
  late int _balance;

  int get balance => _balance;

  bool canAfford(int amount) => amount > 0 && amount <= _balance;

  /// Descuenta una apuesta. Devuelve `false` (sin cambiar nada) si no alcanza.
  bool tryBet(int amount) {
    if (!canAfford(amount)) return false;
    _set(_balance - amount);
    return true;
  }

  /// Suma un premio (o devuelve una apuesta).
  void credit(int amount) {
    if (amount < 0) throw ArgumentError.value(amount, 'amount', 'negativo');
    if (amount == 0) return;
    _set(_balance + amount);
  }

  /// Hay recarga disponible si el saldo está por debajo del objetivo
  /// y hoy todavía no se ha reclamado.
  bool get canClaimDaily =>
      _balance < dailyRefillTarget && _store.getString(_kLastRefill) != _today;

  /// Recarga hasta [dailyRefillTarget]. Devuelve las fichas añadidas (0 si no
  /// tocaba).
  int claimDaily() {
    if (!canClaimDaily) return 0;
    final added = dailyRefillTarget - _balance;
    _store.setString(_kLastRefill, _today);
    _set(dailyRefillTarget);
    return added;
  }

  String get _today {
    final now = _clock();
    return '${now.year}-${now.month}-${now.day}';
  }

  void _set(int value) {
    _balance = value;
    _store.setInt(_kBalance, value);
    notifyListeners();
  }
}
