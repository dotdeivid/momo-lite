import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Reading position (0-based top source line) remembered per file URI. Only the most
/// recent [maxEntries] files are kept.
class PositionStore {
  PositionStore(this._prefs);

  final SharedPreferences _prefs;

  static const _key = 'positions';
  static const maxEntries = 300;

  /// Oldest first (insertion order doubles as recency).
  late final Map<String, int> _map = _load();

  int? positionOf(String uri) => _map[uri];

  Future<void> setPosition(String uri, int line) {
    if (_map[uri] == line && _map.keys.last == uri) return Future.value();
    _map
      ..remove(uri)
      ..[uri] = line;
    while (_map.length > maxEntries) {
      _map.remove(_map.keys.first);
    }
    return _write();
  }

  Future<void> removePosition(String uri) {
    if (_map.remove(uri) == null) return Future.value();
    return _write();
  }

  /// Keeps the position of a renamed file.
  Future<void> movePosition(String from, String to) {
    final line = _map.remove(from);
    if (line == null) return Future.value();
    return setPosition(to, line);
  }

  Future<void> _write() => _map.isEmpty
      ? _prefs.remove(_key)
      : _prefs.setString(_key, jsonEncode(_map));

  Map<String, int> _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, v as int),
      );
    } catch (_) {
      _prefs.remove(_key);
      return {};
    }
  }
}
