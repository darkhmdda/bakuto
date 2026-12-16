/// Versión de la app, inyectada al compilar en GitHub Actions con
/// `--dart-define=BAKUTO_VERSION=...`. En compilaciones locales vale "DEV".
const String kAppVersion = String.fromEnvironment(
  'BAKUTO_VERSION',
  defaultValue: 'DEV',
);

/// Versión de prueba (0.x, antes de la 1.0.0): la recarga diaria da fichas de
/// sobra y sin esperar. Las compilaciones locales ("DEV") y los tests no.
final bool kTestBuild = kAppVersion != 'DEV' && kAppVersion.startsWith('0.');
