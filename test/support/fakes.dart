// Fakes and helpers shared by the end-to-end tests.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momo_lite/app/momo_app.dart';
import 'package:momo_lite/platform/platform_gateway.dart';
import 'package:momo_lite/preview/preview_controller.dart';
import 'package:momo_lite/storage/settings_store.dart';
import 'package:momo_lite/theme/momo_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory device storage standing in for the Android Storage Access Framework.
class FakeGateway implements PlatformGateway {
  final files = <String, DocumentFile>{};

  /// Image bytes by URI.
  final images = <String, Uint8List>{};
  final readImageCalls = <String>[];

  /// Folders the user granted through "Allow folder"; images inside them resolve.
  final grantedFolders = <String>{};

  /// Images that only resolve once their folder was granted.
  final needsGrant = <String>{};

  String? pickOnOpen;
  String? pickedFolder;
  String? initial;
  SharedText? initialShared;
  final shared = <({String? uri, String text, String name})>[];
  final openedUrls = <String>[];
  final keepScreenOn = <bool>[];

  final _uris = StreamController<String>.broadcast();
  final _sharedTexts = StreamController<SharedText>.broadcast();

  /// Simulates an "Open with" intent while the app is running.
  void emitOpen(String uri) => _uris.add(uri);

  /// Simulates "Share → Momo Lite" while the app is running.
  void emitShared(SharedText text) => _sharedTexts.add(text);

  @override
  Stream<String> get openedUris => _uris.stream;

  @override
  Future<String?> initialUri() async => initial;

  @override
  Future<SharedText?> initialSharedText() async {
    final value = initialShared;
    initialShared = null;
    return value;
  }

  @override
  Stream<SharedText> get sharedTexts => _sharedTexts.stream;

  @override
  Future<DocumentFile?> openDocument() async =>
      pickOnOpen == null ? null : files[pickOnOpen];

  @override
  Future<DocumentFile> readDocument(String uri) async {
    final file = files[uri];
    if (file == null) throw Exception('not found: $uri');
    return file;
  }

  /// Joins [relativePath] to [baseUri]'s folder; `null` when nothing is there.
  @override
  Future<String?> resolveRelative({
    String? baseUri,
    required String relativePath,
  }) async {
    if (baseUri == null) return null;
    final folder = baseUri.substring(0, baseUri.lastIndexOf('/'));
    final uri = '$folder/$relativePath';
    if (needsGrant.contains(uri) && !grantedFolders.contains(folder)) {
      return null;
    }
    return files.containsKey(uri) || images.containsKey(uri) ? uri : null;
  }

  @override
  Future<ImageBytes> readImage(String uri) async {
    readImageCalls.add(uri);
    return (bytes: images[uri]!, mime: 'image/png');
  }

  @override
  Future<DocumentRef?> pickFolder({String? initialUri}) async {
    final folder = pickedFolder;
    if (folder == null) return null;
    grantedFolders.add(folder);
    return DocumentRef(uri: folder, name: folder.split('/').last);
  }

  @override
  Future<String?> parentFolderHint(String uri) async =>
      uri.substring(0, uri.lastIndexOf('/'));

  @override
  Future<bool> openUrl(String url) async {
    openedUrls.add(url);
    return true;
  }

  @override
  Future<void> setKeepScreenOn(bool on) async => keepScreenOn.add(on);

  @override
  Future<void> share({
    String? uri,
    required String text,
    required String name,
  }) async => shared.add((uri: uri, text: text, name: name));

  @override
  Future<AppVersion> appVersion() async =>
      const AppVersion(name: '1.0.0', build: '1');
}

/// Records what the app asks the preview to show.
class FakePreview implements PreviewController {
  final rendered = <String>[];
  String? lastTheme;
  final scrolled = <int>[];
  final searches = <String>[];
  final imageBatches = <Map<String, String>>[];
  int resets = 0;
  int top = 0;

  final _status = ValueNotifier(SearchStatus.empty);
  final _links = StreamController<String>.broadcast();
  final _imageRequests = StreamController<List<String>>.broadcast();
  final _copies = StreamController<String>.broadcast();
  final _scrolls = StreamController<PreviewScroll>.broadcast();

  void tapLink(String href) => _links.add(href);
  void copyCode(String text) => _copies.add(text);
  void scroll(PreviewScroll dir) => _scrolls.add(dir);
  void requestImages(List<String> srcs) => _imageRequests.add(srcs);

  /// What the page reports after a search.
  void reportHits(int current, int total) =>
      _status.value = SearchStatus(current, total);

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
  Future<void> setImages(Map<String, String> next) async =>
      imageBatches.add(next);

  @override
  Future<void> resetImages() async => resets++;

  @override
  Future<void> setAppearance(
    MomoTheme theme,
    MomoFont font, [
    MomoStyle style = quietPageStyle,
    double textScale = 1.0,
  ]) async => lastTheme = previewThemeScript(theme, font, style, textScale);
  @override
  Future<void> render(String markdown) async => rendered.add(markdown);
  @override
  Future<void> search(String query) async => searches.add(query);
  @override
  Future<void> searchStep(int delta) async {}
  @override
  Future<void> clearSearch() async => searches.add('');
  @override
  Future<void> scrollToLine(int line) async => scrolled.add(line);
  @override
  Future<int> topLine() async => top;
  @override
  Widget buildView(BuildContext context) =>
      const SizedBox.expand(key: Key('preview'));
  @override
  void dispose() {}
}

Future<(FakeGateway, FakePreview, SharedPreferences)> pumpApp(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  void Function(FakeGateway)? setup,
}) async {
  // A 412×915 dp portrait phone.
  tester.view.physicalSize = const Size(824, 1830);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final gateway = FakeGateway();
  setup?.call(gateway);
  final preview = FakePreview();
  // A fresh launch: unmount any app an earlier call pumped, so its state is not reused.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MomoApp(gateway: gateway, store: SettingsStore(sp), preview: preview),
  );
  await tester.pumpAndSettle();
  return (gateway, preview, sp);
}

/// A Markdown file at [uri].
DocumentFile mdFile(String uri, String text) =>
    DocumentFile(uri: uri, name: uri.split('/').last, text: text);

Future<void> chooseMenu(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// The document named in the top bar.
void expectOpenDocument(WidgetTester tester, String name) =>
    expect(tester.widget<Text>(find.byKey(const Key('file-name'))).data, name);

/// Longer than the home snackbar duration (3 s): the toast is gone.
const kSnackbarGone = Duration(seconds: 4);
