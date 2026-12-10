import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:momo_lite/storage/position_store.dart';
import 'package:momo_lite/storage/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(SettingsStore, SharedPreferences)> _store(
  Map<String, Object> values,
) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  return (SettingsStore(prefs), prefs);
}

void main() {
  test('reading positions are capped to the newest entries', () async {
    final (store, prefs) = await _store({});
    for (var i = 0; i < PositionStore.maxEntries + 5; i++) {
      await store.setPosition('f$i', i);
    }
    expect(store.positionOf('f4'), isNull);
    expect(store.positionOf('f5'), 5);
    expect(
      (jsonDecode(prefs.getString('positions')!) as Map).length,
      PositionStore.maxEntries,
    );
  });

  test('corrupt preferences read as empty instead of crashing', () async {
    final (store, prefs) = await _store({
      'positions': '[1,2',
      'recent': '{"oops"',
    });
    expect(store.positionOf('any'), isNull);
    expect(store.recent, isEmpty);
    expect(prefs.containsKey('recent'), isFalse);
    expect(prefs.containsKey('positions'), isFalse);
  });
}
