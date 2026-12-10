import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme/momo_theme.dart';

/// Search progress reported by the preview (`current` is 1-based, 0 when no hits).
@immutable
class SearchStatus {
  const SearchStatus(this.current, this.total);

  static const empty = SearchStatus(0, 0);

  final int current;
  final int total;
}

/// Scroll direction reported by the preview (throttled on direction changes).
enum PreviewScroll { up, down }

/// JavaScript that configures `assets/preview/preview.js` for an appearance.
String previewThemeScript(
  MomoTheme theme,
  MomoFont font, [
  MomoStyle style = quietPageStyle,
  double textScale = 1.0,
]) {
  final reading = style.readingFamily(font);
  final fonts = {'body': reading, 'heading': reading, 'mono': monoFamily};
  final vars = {
    ...theme.cssVariables,
    ...style.cssVariables,
    '--text-scale': _number(textScale),
  };
  return 'momo.setTheme(${jsonEncode(vars)}, ${jsonEncode(fonts)}, ${theme.isDark})';
}

/// `1.2` → `"1.2"`, `1.0` → `"1"`: stable text for the CSS variable.
String _number(double value) {
  final fixed = value.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// Port to the rendered Markdown preview.
abstract class PreviewController {
  ValueListenable<SearchStatus> get searchStatus;

  /// Links tapped in the preview that are not in-page anchors.
  Stream<String> get links;

  /// Raw `src` values of relative images found after each render.
  Stream<List<String>> get imageRequests;

  /// Code block text the user asked to copy.
  Stream<String> get copies;

  /// Scroll direction changes while reading.
  Stream<PreviewScroll> get scrolls;

  /// Injects resolved images as `{rawSrc: dataUrl}`.
  Future<void> setImages(Map<String, String> images);

  /// Forgets injected images (another document was opened).
  Future<void> resetImages();

  Future<void> setAppearance(
    MomoTheme theme,
    MomoFont font, [
    MomoStyle style = quietPageStyle,
    double textScale = 1.0,
  ]);

  Future<void> render(String markdown);
  Future<void> search(String query);
  Future<void> searchStep(int delta);
  Future<void> clearSearch();
  Future<void> scrollToLine(int line);
  Future<int> topLine();

  Widget buildView(BuildContext context);
  void dispose();
}

/// Preview backed by one warm WebView running markdown-it + KaTeX + highlight.js.
class WebViewPreviewController implements PreviewController {
  WebViewPreviewController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel(
        'Momo',
        onMessageReceived: (m) => _onMessage(m.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            // Only the preview page itself loads here; any other local URL is ignored so a
            // document can never replace the preview.
            final url = request.url;
            if (url.startsWith('file:')) {
              return url
                      .split('#')
                      .first
                      .endsWith('/assets/preview/preview.html')
                  ? NavigationDecision.navigate
                  : NavigationDecision.prevent;
            }
            _links.add(url);
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadFlutterAsset('assets/preview/preview.html');
  }

  late final WebViewController _web;
  final _ready = Completer<void>();
  final _status = ValueNotifier(SearchStatus.empty);
  final _links = StreamController<String>.broadcast();
  final _imageRequests = StreamController<List<String>>.broadcast();
  final _copies = StreamController<String>.broadcast();
  final _scrolls = StreamController<PreviewScroll>.broadcast();
  bool _closed = false;
  bool _timedOut = false;
  String? _rendered;
  String? _themeScript;
  // Mirrors what the page holds, to replay it when the page reloads.
  final _images = <String, String>{};
  static const _readyTimeout = Duration(seconds: 15);

  @override
  ValueListenable<SearchStatus> get searchStatus => _status;

  @override
  Stream<String> get links => _links.stream;

  @override
  Stream<List<String>> get imageRequests => _imageRequests.stream;

  @override
  Stream<String> get copies => _copies.stream;

  @override
  Stream<PreviewScroll> get scrolls => _scrolls.stream;

  @override
  Future<void> setImages(Map<String, String> images) {
    _images.addAll(images);
    return _run('momo.setImages(${jsonEncode(images)})');
  }

  @override
  Future<void> resetImages() {
    // A new document: render again even if its text equals the previous one.
    _rendered = null;
    _images.clear();
    return _run('momo.resetImages()');
  }

  void _onMessage(String raw) {
    try {
      _handleMessage(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // A malformed message from the page must never break the preview.
    }
  }

  void _handleMessage(Map<String, dynamic> msg) {
    switch (msg['type']) {
      case 'ready':
        if (!_ready.isCompleted) {
          _ready.complete();
          // Calls that timed out waiting for the first ready never reached the page.
          if (_timedOut) _replay();
        } else {
          _replay();
        }
      case 'search':
        _status.value = SearchStatus(
          msg['current'] as int,
          msg['total'] as int,
        );
      case 'link':
        _links.add(msg['href'] as String);
      case 'images':
        _imageRequests.add((msg['srcs'] as List<dynamic>).cast<String>());
      case 'copy':
        _copies.add(msg['text'] as String);
      case 'scroll':
        _scrolls.add(
          msg['dir'] == 'up' ? PreviewScroll.up : PreviewScroll.down,
        );
    }
  }

  /// The page reloaded (its renderer process was killed): it starts blank, so send
  /// the appearance, the last render and the images again.
  void _replay() {
    final theme = _themeScript;
    final text = _rendered;
    _themeScript = null;
    _rendered = null;
    if (_closed) return;
    unawaited(() async {
      try {
        if (theme != null) {
          _themeScript = theme;
          await _web.runJavaScript(theme);
        }
        if (_images.isNotEmpty) {
          await _web.runJavaScript('momo.setImages(${jsonEncode(_images)})');
        }
        if (text != null) {
          _rendered = text;
          await _web.runJavaScript('momo.render(${jsonEncode(text)})');
        }
      } catch (_) {}
    }());
  }

  Future<void> _awaitReady() => _ready.future.timeout(
    _readyTimeout,
    onTimeout: () {
      _timedOut = true;
      throw TimeoutException('The preview did not become ready');
    },
  );

  Future<void> _run(String js) async {
    await _awaitReady();
    await _web.runJavaScript(js);
  }

  @override
  Future<void> setAppearance(
    MomoTheme theme,
    MomoFont font, [
    MomoStyle style = quietPageStyle,
    double textScale = 1.0,
  ]) {
    final script = previewThemeScript(theme, font, style, textScale);
    if (script == _themeScript) return Future.value();
    _themeScript = script;
    return _run(script);
  }

  @override
  Future<void> render(String markdown) {
    if (markdown == _rendered) return Future.value();
    _rendered = markdown;
    return _run('momo.render(${jsonEncode(markdown)})');
  }

  @override
  Future<void> search(String query) =>
      _run('momo.search(${jsonEncode(query)})');

  @override
  Future<void> searchStep(int delta) => _run('momo.searchStep($delta)');

  @override
  Future<void> clearSearch() => _run('momo.clearSearch()');

  @override
  Future<void> scrollToLine(int line) => _run('momo.scrollToLine($line)');

  @override
  Future<int> topLine() async {
    await _awaitReady();
    final result = await _web.runJavaScriptReturningResult('momo.topLine()');
    return num.tryParse(result.toString())?.toInt() ?? 0;
  }

  @override
  Widget buildView(BuildContext context) => WebViewWidget(controller: _web);

  @override
  void dispose() {
    _closed = true;
    _status.dispose();
    _links.close();
    _imageRequests.close();
    _copies.close();
    _scrolls.close();
  }
}
