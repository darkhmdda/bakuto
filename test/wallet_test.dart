import 'package:bakuto/core/storage.dart';
import 'package:bakuto/core/version.dart';
import 'package:bakuto/core/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryStore store;
  late DateTime now;
  Wallet wallet() => Wallet(store, clock: () => now);

  setUp(() {
    store = MemoryStore();
    now = DateTime(2026, 12, 15, 10);
  });

  test('empieza con el saldo inicial', () {
    expect(wallet().balance, Wallet.startingBalance);
  });

  test('apostar descuenta y no permite pasarse del saldo', () {
    final w = wallet();
    expect(w.tryBet(300), isTrue);
    expect(w.balance, 700);
    expect(w.tryBet(701), isFalse);
    expect(w.tryBet(0), isFalse);
    expect(w.tryBet(-5), isFalse);
    expect(w.balance, 700);
  });

  test('los premios suman y no admiten negativos', () {
    final w = wallet()..credit(250);
    expect(w.balance, 1250);
    expect(() => w.credit(-1), throwsArgumentError);
  });

  test('el saldo persiste entre sesiones', () {
    wallet().tryBet(400);
    expect(wallet().balance, 600);
  });

  test('recarga diaria: solo por debajo del objetivo y una vez al día', () {
    final w = wallet();
    expect(w.canClaimDaily, isFalse); // con 1000 no hace falta

    w.tryBet(900);
    expect(w.canClaimDaily, isTrue);
    expect(w.claimDaily(), 900);
    expect(w.balance, Wallet.dailyRefillTarget);

    w.tryBet(500);
    expect(w.canClaimDaily, isFalse); // ya reclamada hoy
    expect(w.claimDaily(), 0);

    now = now.add(const Duration(days: 1));
    expect(w.canClaimDaily, isTrue);
    expect(w.claimDaily(), 500);
  });

  test('la recarga nunca quita fichas a quien tiene de sobra', () {
    final w = wallet()..credit(5000);
    expect(w.claimDaily(), 0);
    expect(w.balance, 6000);
  });

  test('en versiones de prueba la recarga da 100.000 sin límite', () {
    final w = Wallet(MemoryStore(), testing: true);
    expect(w.canClaimDaily, isTrue);
    expect(w.claimDaily(), Wallet.testerRefill);
    expect(w.canClaimDaily, isTrue);
    w.claimDaily();
    expect(w.balance, Wallet.startingBalance + 2 * Wallet.testerRefill);
  });

  test('las compilaciones locales y los tests usan la recarga normal', () {
    expect(Wallet(MemoryStore()).testing, isFalse);
  });

  test('mesa de póker: sentarse, levantarse y recuperar si se cierra', () {
    final w = wallet();
    expect(w.sitDown(1500), isFalse);
    expect(w.sitDown(500), isTrue);
    expect(w.balance, 500);
    expect(w.atTable, 500);
    w.updateTable(730);
    w.standUp(730);
    expect(w.balance, 1230);
    expect(w.atTable, 0);

    // La app se cierra con 420 fichas en la mesa: vuelven al abrirla.
    w.sitDown(500);
    w.updateTable(420);
    final again = wallet();
    expect(again.balance, 730 + 420);
    expect(again.atTable, 0);
  });

  test('desde la 1.0.0 la recarga vuelve a ser diaria', () {
    expect(isTestVersion('0.7.4'), isTrue);
    expect(isTestVersion('1.0.0'), isFalse);
    expect(isTestVersion('1.2.3'), isFalse);
    expect(isTestVersion('DEV'), isFalse);
    // Una 1.0.0 (testing: false) solo recarga una vez al día.
    final w = Wallet(MemoryStore(), testing: false);
    w.tryBet(900);
    expect(w.claimDaily(), 900);
    expect(w.canClaimDaily, isFalse);
    expect(w.claimDaily(), 0);
  });
}
