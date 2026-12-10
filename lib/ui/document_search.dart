import 'package:flutter/foundation.dart';

import '../preview/preview_controller.dart';

/// Find in the open document: the preview page searches its rendered text and reports
/// `current / total` through [status].
class DocumentSearch {
  DocumentSearch({required this._preview});

  final PreviewController _preview;

  ValueListenable<SearchStatus> get status => _preview.searchStatus;

  void run(String query) =>
      query.isEmpty ? _preview.clearSearch() : _preview.search(query);

  /// Moves to the next ([delta] 1) or previous (-1) hit, wrapping around.
  void step(int delta) => _preview.searchStep(delta);

  void clear() => _preview.clearSearch();
}
