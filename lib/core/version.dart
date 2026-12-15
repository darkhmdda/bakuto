/// Versión de la app, inyectada al compilar en GitHub Actions con
/// `--dart-define=BAKUTO_VERSION=...`. En compilaciones locales vale "DEV".
const String kAppVersion = String.fromEnvironment(
  'BAKUTO_VERSION',
  defaultValue: 'DEV',
);
