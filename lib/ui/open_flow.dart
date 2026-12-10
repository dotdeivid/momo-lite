import 'dart:async';

import '../document/reader_controller.dart';
import '../platform/models.dart';

/// Shows a message to the user (a toast).
typedef Notify = void Function(String message);

/// The flows that replace the open document: opening by uri, a picked file, going back
/// through links and shared text. They run one at a time, in the order requested, so
/// two quick taps, a link during a load or an "Open with" intent cannot load in
/// parallel and leave the screen showing another file's text.
class OpenFlow {
  OpenFlow({
    required this._reader,
    required this._beforeReplace,
    required this._showOpened,
    required this._notify,
  });

  final ReaderController _reader;

  /// What changes on screen whenever another document replaces the open one.
  final Future<void> Function() _beforeReplace;

  /// Shows the document just loaded (preview and saved position).
  final Future<void> Function() _showOpened;
  final Notify _notify;

  Future<void> _tail = Future<void>.value();

  /// Runs [action] after every earlier flow has finished, whatever its outcome.
  Future<T> serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Opens [uri]. Returns whether it opened.
  Future<bool> open(String uri, {bool fromLink = false}) => serial(() async {
    if (!await _reader.open(
      uri,
      fromLink: fromLink,
      beforeLoad: _beforeReplace,
    )) {
      _notify('Could not open the file. It may have been moved or deleted.');
      return false;
    }
    await _showOpened();
    return true;
  });

  /// Asks [pick] for a file, then opens it.
  Future<void> openPicked(Future<DocumentFile?> Function() pick) =>
      serial(() async {
        try {
          final file = await pick();
          if (file == null) return;
          await _beforeReplace();
          await _reader.load(file);
          await _showOpened();
        } catch (_) {
          _notify('Could not open the file.');
        }
      });

  Future<void> goBack() => serial(() async {
    if (!_reader.canGoBack) return;
    if (await _reader.goBack(beforeLoad: _beforeReplace)) {
      await _showOpened();
    } else {
      _notify('Could not open the file. It may have been moved or deleted.');
    }
  });

  /// Text shared into the app is shown as a document.
  Future<void> sharedText(SharedText shared) => serial(() async {
    await _beforeReplace();
    await _reader.showShared(shared);
    await _showOpened();
  });
}
