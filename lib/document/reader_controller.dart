import 'package:material_ui/material_ui.dart';

import '../platform/models.dart';
import '../platform/ports.dart';
import '../storage/settings_store.dart';

/// The document being read: its text, where it came from, and the documents left
/// through links. No widgets and no dialogs.
class ReaderController extends ChangeNotifier {
  ReaderController({required this._files, required this._store});

  final DocumentFiles _files;
  final SettingsStore _store;
  final _history = <String>[];

  /// File the text came from; `null` for shared text or nothing open.
  String? get uri => _uri;
  String? _uri;

  String get name => _name;
  String _name = '';

  String get text => _text;
  String _text = '';

  /// Whether a document (file or shared text) is on screen.
  bool get hasDocument => _hasDocument;
  bool _hasDocument = false;

  /// Bumped whenever another document replaces the open one, so late async work for
  /// the previous document can tell it is stale.
  int get generation => _generation;
  int _generation = 0;

  /// Documents left through links, newest last.
  bool get canGoBack => _history.isNotEmpty;

  /// Reopens what Android launched the app with, or else the last document. A last
  /// document that can no longer be read is forgotten. Returns whether one opened.
  Future<bool> restoreLast(
    String? launched, {
    Future<void> Function()? beforeLoad,
  }) async {
    final last = _store.lastUri;
    for (final candidate in {?launched, ?last}) {
      if (await _read(candidate, beforeLoad)) return true;
      if (candidate == last) await _store.setLastUri(null);
    }
    return false;
  }

  /// Makes [file] the open document and remembers it in the recents.
  Future<void> load(DocumentFile file) async {
    _show(uri: file.uri, name: file.name, text: file.text);
    await _store.addRecent(DocumentRef(uri: file.uri, name: file.name));
    await _store.setLastUri(file.uri);
  }

  /// Opens [uri]. Links remember the current document for [goBack]; any other way of
  /// opening clears that history. Returns false (and forgets the recent) when it fails,
  /// leaving the open document as it was. [beforeLoad] runs once the file was read.
  Future<bool> open(
    String uri, {
    bool fromLink = false,
    Future<void> Function()? beforeLoad,
  }) async {
    final previous = _uri;
    if (!await _read(uri, beforeLoad)) return false;
    if (fromLink) {
      if (previous != null && previous != uri) _history.add(previous);
    } else {
      _history.clear();
    }
    notifyListeners();
    return true;
  }

  /// Reopens the document left through the last link; it leaves the history either way.
  Future<bool> goBack({Future<void> Function()? beforeLoad}) async {
    final opened = await _read(_history.removeLast(), beforeLoad);
    notifyListeners();
    return opened;
  }

  /// Shows text shared from another app. It is not a file, so it is not remembered.
  Future<void> showShared(SharedText shared) async {
    _history.clear();
    _show(uri: null, name: shared.name ?? 'Shared text', text: shared.text);
    await _store.setLastUri(null);
  }

  Future<bool> _read(String uri, Future<void> Function()? beforeLoad) async {
    final DocumentFile file;
    try {
      file = await _files.readDocument(uri);
    } catch (_) {
      await _store.removeRecent(uri);
      return false;
    }
    await beforeLoad?.call();
    await load(file);
    return true;
  }

  void _show({
    required String? uri,
    required String name,
    required String text,
  }) {
    _generation++;
    _uri = uri;
    _name = name;
    _text = text.replaceAll('\r\n', '\n');
    _hasDocument = true;
    notifyListeners();
  }
}
