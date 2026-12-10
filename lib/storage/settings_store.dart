import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../platform/platform_gateway.dart';
import 'position_store.dart';

/// Persists appearance, the last opened file and the recent files; reading positions
/// are delegated to [PositionStore].
class SettingsStore {
  SettingsStore(this._prefs) : _positions = PositionStore(_prefs);

  static Future<SettingsStore> load() async =>
      SettingsStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  final PositionStore _positions;

  static const _themeKey = 'theme';
  static const _fontKey = 'font';
  static const _styleKey = 'style';
  static const _textScaleKey = 'text_scale';
  static const _lastUriKey = 'last_uri';
  static const _recentKey = 'recent';
  static const maxRecent = 20;

  String? get themeId => _prefs.getString(_themeKey);
  String? get fontId => _prefs.getString(_fontKey);
  String? get styleId => _prefs.getString(_styleKey);
  double? get textScale => _prefs.getDouble(_textScaleKey);

  String? get lastUri => _prefs.getString(_lastUriKey);

  Future<void> saveAppearance({
    required String themeId,
    required String fontId,
    required String styleId,
    required double textScale,
  }) async {
    await _prefs.setString(_themeKey, themeId);
    await _prefs.setString(_fontKey, fontId);
    await _prefs.setString(_styleKey, styleId);
    await _prefs.setDouble(_textScaleKey, textScale);
  }

  Future<void> setLastUri(String? uri) => uri == null
      ? _prefs.remove(_lastUriKey)
      : _prefs.setString(_lastUriKey, uri);

  /// Reading position (0-based top source line) remembered per file URI.
  int? positionOf(String uri) => _positions.positionOf(uri);

  Future<void> setPosition(String uri, int line) =>
      _positions.setPosition(uri, line);

  /// The recent files; a corrupt value counts as empty and is dropped.
  List<DocumentRef> get recent {
    final raw = _prefs.getString(_recentKey);
    if (raw == null) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return [
        for (final e in list.cast<Map<String, dynamic>>())
          DocumentRef(uri: e['uri'] as String, name: e['name'] as String),
      ];
    } catch (_) {
      _prefs.remove(_recentKey);
      return const [];
    }
  }

  /// Moves [ref] to the top of the recent list.
  Future<void> addRecent(DocumentRef ref) async {
    final next = [
      ref,
      ...recent.where((r) => r.uri != ref.uri),
    ].take(maxRecent).toList();
    await _writeRecent(next);
  }

  Future<void> removeRecent(String uri) =>
      _writeRecent(recent.where((r) => r.uri != uri).toList());

  Future<void> _writeRecent(List<DocumentRef> list) => _prefs.setString(
    _recentKey,
    jsonEncode([
      for (final r in list) {'uri': r.uri, 'name': r.name},
    ]),
  );
}
