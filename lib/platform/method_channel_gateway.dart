import 'dart:async';

import 'package:flutter/services.dart';

import 'models.dart';
import 'ports.dart';

/// [PlatformGateway] over the `dev.momo/platform` method channel (MainActivity.kt).
class MethodChannelPlatformGateway implements PlatformGateway {
  MethodChannelPlatformGateway() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onOpenUri') {
        _uris.add(call.arguments as String);
      } else if (call.method == 'onSharedText') {
        _shared$.add(_shared(call.arguments as Map<Object?, Object?>));
      }
    });
  }

  static const _channel = MethodChannel('dev.momo/platform');
  final _uris = StreamController<String>.broadcast();
  final _shared$ = StreamController<SharedText>.broadcast();

  @override
  Stream<String> get openedUris => _uris.stream;

  @override
  Future<String?> initialUri() =>
      _channel.invokeMethod<String>('getInitialUri');

  @override
  Future<SharedText?> initialSharedText() async {
    final map = await _channel.invokeMapMethod<String, String?>(
      'getInitialSharedText',
    );
    return map == null ? null : _shared(map);
  }

  @override
  Stream<SharedText> get sharedTexts => _shared$.stream;

  @override
  Future<DocumentFile?> openDocument() async {
    final map = await _channel.invokeMapMethod<String, String>('openDocument');
    return map == null ? null : _file(map);
  }

  @override
  Future<DocumentFile> readDocument(String uri) async {
    final map = await _channel.invokeMapMethod<String, String>('readDocument', {
      'uri': uri,
    });
    return _file(map!);
  }

  @override
  Future<String?> resolveRelative({
    String? baseUri,
    required String relativePath,
  }) => _channel.invokeMethod<String>('resolveRelative', {
    'baseUri': baseUri,
    'relativePath': relativePath,
  });

  @override
  Future<ImageBytes> readImage(String uri) async {
    final map = (await _channel.invokeMapMethod<String, dynamic>('readImage', {
      'uri': uri,
    }))!;
    return (bytes: map['bytes'] as Uint8List, mime: map['mime'] as String);
  }

  @override
  Future<DocumentRef?> pickFolder({String? initialUri}) async {
    final map = await _channel.invokeMapMethod<String, String>('pickFolder', {
      'initialUri': initialUri,
    });
    return map == null
        ? null
        : DocumentRef(uri: map['uri']!, name: map['name']!);
  }

  @override
  Future<String?> parentFolderHint(String uri) =>
      _channel.invokeMethod<String>('parentFolderHint', {'uri': uri});

  @override
  Future<bool> openUrl(String url) async =>
      await _channel.invokeMethod<bool>('openUrl', {'url': url}) ?? false;

  @override
  Future<void> setKeepScreenOn(bool on) =>
      _channel.invokeMethod<void>('setKeepScreenOn', {'on': on});

  @override
  Future<void> share({
    String? uri,
    required String text,
    required String name,
  }) => _channel.invokeMethod<void>('share', {
    'uri': uri,
    'text': text,
    'name': name,
  });

  @override
  Future<AppVersion> appVersion() async {
    final m = await _channel.invokeMapMethod<String, Object?>('appVersion');
    return AppVersion(
      name: m!['name']! as String,
      build: m['build']! as String,
    );
  }

  SharedText _shared(Map<Object?, Object?> m) => SharedText(
    text: (m['text'] as String?) ?? '',
    name: m['name'] as String?,
  );

  DocumentFile _file(Map<String, String> m) =>
      DocumentFile(uri: m['uri']!, name: m['name']!, text: m['text'] ?? '');
}
