import 'package:shared_preferences/shared_preferences.dart';

/// Almacén clave-valor mínimo. Permite usar memoria en los tests.
abstract interface class KeyValueStore {
  int? getInt(String key);
  bool? getBool(String key);
  String? getString(String key);
  Future<void> setInt(String key, int value);
  Future<void> setBool(String key, bool value);
  Future<void> setString(String key, String value);
}

class PrefsStore implements KeyValueStore {
  PrefsStore(this._prefs);

  static Future<PrefsStore> open() async =>
      PrefsStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  @override
  int? getInt(String key) => _prefs.getInt(key);
  @override
  bool? getBool(String key) => _prefs.getBool(key);
  @override
  String? getString(String key) => _prefs.getString(key);
  @override
  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);
  @override
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);
  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);
}

class MemoryStore implements KeyValueStore {
  final Map<String, Object> _data = {};

  @override
  int? getInt(String key) => _data[key] as int?;
  @override
  bool? getBool(String key) => _data[key] as bool?;
  @override
  String? getString(String key) => _data[key] as String?;
  @override
  Future<void> setInt(String key, int value) async => _data[key] = value;
  @override
  Future<void> setBool(String key, bool value) async => _data[key] = value;
  @override
  Future<void> setString(String key, String value) async => _data[key] = value;
}
