import 'package:flutter/foundation.dart';

import 'storage.dart';
import 'version.dart';

/// Monedero de fichas virtuales, compartido por todos los juegos.
///
/// Las fichas no se compran ni se canjean. Si te quedas corto, una vez al día
/// puedes recargar gratis hasta [dailyRefillTarget].
///
/// En las versiones de prueba (0.x) la recarga no tiene límite y da
/// [testerRefill] fichas cada vez, para poder probar sin esperar al día
/// siguiente. Desde la 1.0.0 vuelve a ser una vez al día.
class Wallet extends ChangeNotifier {
  Wallet(this._store, {DateTime Function()? clock, bool? testing})
    : _clock = clock ?? DateTime.now,
      testing = testing ?? kTestBuild {
    _balance = _store.getInt(_kBalance) ?? startingBalance;
    // Fichas que se quedaron en una mesa (la app se cerró sin levantarse):
    // vuelven al monedero.
    final left = _store.getInt(_kTable) ?? 0;
    if (left > 0) {
      _store.setInt(_kTable, 0);
      _set(_balance + left);
    }
    // Al pasar a la 1.0 se ajustan una sola vez los saldos inflados por las
    // recargas de prueba (100.000 fichas cada una) a [postTestCap].
    if (!this.testing && _store.getInt(_kTestCapDone) == null) {
      _store.setInt(_kTestCapDone, 1);
      if (_balance > postTestCap) _set(postTestCap);
    }
  }

  static const int startingBalance = 1000;
  static const int dailyRefillTarget = 1000;
  static const int testerRefill = 100000;

  /// Saldo máximo con el que se queda quien venga de las versiones de prueba.
  static const int postTestCap = 5000;

  /// Recarga de pruebas: sin límite y de [testerRefill] fichas.
  final bool testing;

  static const _kBalance = 'wallet.balance';
  static const _kLastRefill = 'wallet.lastRefillDay';
  static const _kTable = 'wallet.atTable';
  static const _kTestCapDone = 'wallet.ajustePruebas';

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
      testing ||
      _balance < dailyRefillTarget && _store.getString(_kLastRefill) != _today;

  /// Recarga hasta [dailyRefillTarget]. Devuelve las fichas añadidas (0 si no
  /// tocaba).
  int claimDaily() {
    if (!canClaimDaily) return 0;
    if (testing) {
      credit(testerRefill);
      return testerRefill;
    }
    final added = dailyRefillTarget - _balance;
    _store.setString(_kLastRefill, _today);
    _set(dailyRefillTarget);
    return added;
  }

  // --- Mesas con fichas propias (póker) --------------------------------------

  /// Fichas sentadas en una mesa: salen del saldo y vuelven al levantarse.
  int get atTable => _store.getInt(_kTable) ?? 0;

  /// Se sienta con [amount] fichas. `false` si no alcanza.
  bool sitDown(int amount) {
    if (!tryBet(amount)) return false;
    _store.setInt(_kTable, atTable + amount);
    return true;
  }

  /// Apunta cuántas fichas tienes delante (por si la app se cierra).
  void updateTable(int stack) {
    if (stack < 0) throw ArgumentError.value(stack, 'stack');
    _store.setInt(_kTable, stack);
  }

  /// Se levanta con [stack] fichas, que vuelven al saldo.
  void standUp(int stack) {
    _store.setInt(_kTable, 0);
    credit(stack);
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
