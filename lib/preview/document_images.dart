import 'dart:convert';

import '../platform/ports.dart';

/// Images of the open document, resolved from their raw `src` to data URLs.
class DocumentImages {
  DocumentImages(this._files);

  final DocumentFiles _files;
  final _resolved = <String, String>{};
  final _inFlight = <String, Future<String?>>{};
  bool _folderAsked = false;

  static const _parallel = 4;

  /// Everything resolved so far, by raw `src`.
  Map<String, String> get resolved => Map.unmodifiable(_resolved);

  /// Another document replaced the open one.
  void reset() {
    _resolved.clear();
    _folderAsked = false;
    _inFlight.clear();
  }

  /// [srcs] not resolved yet.
  List<String> pending(List<String> srcs) =>
      srcs.where((s) => !_resolved.containsKey(s)).toList();

  /// Resolves relative [srcs] against [baseUri]'s folder, a few at a time. Returns what was found; what was not goes to
  /// [unresolved]. A src already being read for an earlier call is awaited, not read again.
  Future<Map<String, String>> resolve(
    List<String> srcs, {
    required String? baseUri,
    List<String>? unresolved,
  }) async {
    final found = <String, String>{};
    final unique = srcs.toSet().toList();
    for (var i = 0; i < unique.length; i += _parallel) {
      await Future.wait([
        for (final src in unique.skip(i).take(_parallel))
          _resolveOne(src, baseUri).then((url) {
            if (url == null) {
              unresolved?.add(src);
            } else {
              found[src] = url;
            }
          }),
      ]);
    }
    return found;
  }

  Future<String?> _resolveOne(String src, String? baseUri) => _inFlight
      .putIfAbsent(src, () async {
        try {
          final uri = await _files.resolveRelative(
            baseUri: baseUri,
            relativePath: src,
          );
          if (uri == null) return null;
          final image = await _files.readImage(uri);
          return 'data:${image.mime};base64,${base64Encode(image.bytes)}';
        } catch (_) {
          return null;
        }
      })
      .whenComplete(() => _inFlight.remove(src));

  /// Stores [found] and returns only the entries that were not known yet.
  Map<String, String> addAll(Map<String, String> found) {
    final added = {
      for (final e in found.entries)
        if (!_resolved.containsKey(e.key)) e.key: e.value,
    };
    _resolved.addAll(added);
    return added;
  }

  /// True only the first time per document: offer "Allow folder" once.
  bool takeFolderPrompt() {
    if (_folderAsked) return false;
    _folderAsked = true;
    return true;
  }
}
