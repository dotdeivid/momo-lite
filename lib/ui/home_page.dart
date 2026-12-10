import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../document/links.dart';
import '../document/reader_controller.dart';
import '../platform/platform_gateway.dart';
import '../preview/document_images.dart';
import '../preview/preview_controller.dart';
import '../storage/settings_store.dart';
import '../theme/momo_theme.dart';
import 'chrome.dart';
import 'dialogs.dart';
import 'document_search.dart';
import 'open_flow.dart';

/// The single screen: top bar, search and the rendered document.
///
/// It composes the pieces and talks to the user (dialogs, toasts). What is open lives
/// in [ReaderController].
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.gateway,
    required this.store,
    required this.preview,
    required this.onAppearanceChanged,
    required this.onAppearancePreview,
  });

  final PlatformGateway gateway;
  final SettingsStore store;
  final PreviewController preview;
  final AppearancePreview onAppearanceChanged;
  final AppearancePreview onAppearancePreview;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  late final _reader = ReaderController(
    files: widget.gateway,
    store: widget.store,
  );
  late final _images = DocumentImages(widget.gateway);
  late final _opening = OpenFlow(
    reader: _reader,
    beforeReplace: _beforeReplace,
    showOpened: _showOpened,
    notify: _toast,
  );
  late final _search = DocumentSearch(preview: widget.preview);

  final _findController = TextEditingController();
  final _findFocus = FocusNode();
  final _subscriptions = <StreamSubscription<Object?>>[];

  bool _findOpen = false;
  bool _barsHidden = false;
  bool _background = false;
  bool _keepOn = false;

  PreviewController get _preview => widget.preview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reader.addListener(_refresh);
    _subscriptions
      ..add(_preview.links.listen(_onLink))
      ..add(_preview.imageRequests.listen(_onImageRequests))
      ..add(widget.gateway.openedUris.listen(_opening.open))
      ..add(widget.gateway.sharedTexts.listen(_opening.sharedText))
      ..add(_preview.copies.listen(_onCopy))
      ..add(_preview.scrolls.listen(_onPreviewScroll));
    _startup();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final a = Appearance.of(context);
    _preview.setAppearance(a.theme, a.font, a.style, a.textScale);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subscriptions) {
      s.cancel();
    }
    _reader.dispose();
    _findController.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _rememberPosition();
    }
    _background =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    _syncKeepAwake();
  }

  /// Keeps the screen on only while a document is read in the foreground.
  void _syncKeepAwake() {
    final want = _reader.hasDocument && !_background;
    if (want == _keepOn) return;
    _keepOn = want;
    widget.gateway.setKeepScreenOn(want).catchError((_) {});
  }

  void _refresh() {
    _syncKeepAwake();
    if (mounted) setState(() {});
  }

  void _toast(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    final a = Appearance.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(fontFamily: a.font.ui, color: a.theme.onPrimary),
        ),
        backgroundColor: a.theme.primary,
        action: action,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ---- startup ------------------------------------------------------------------------------

  Future<void> _startup() async {
    final shared = await widget.gateway.initialSharedText();
    if (shared != null) return _opening.sharedText(shared);
    final initial = await widget.gateway.initialUri();
    await _opening.serial(() async {
      if (await _reader.restoreLast(initial, beforeLoad: _beforeReplace)) {
        await _showOpened();
      }
    });
  }

  // ---- opening documents --------------------------------------------------------------------

  /// What changes on screen whenever another document replaces the open one.
  Future<void> _beforeReplace() async {
    await _rememberPosition();
    _images.reset();
    unawaited(_preview.resetImages());
    _revealBars();
    _closeFind();
  }

  /// Shows the document just loaded: preview and saved position.
  Future<void> _showOpened() async {
    final generation = _reader.generation;
    await _preview.render(_reader.text);
    final uri = _reader.uri;
    // Another document replaced this one while it rendered: it shows itself.
    if (!mounted || uri == null || generation != _reader.generation) return;
    await _preview.scrollToLine(widget.store.positionOf(uri) ?? 0);
  }

  /// Stores the top visible line for the current file.
  Future<void> _rememberPosition() async {
    final uri = _reader.uri;
    if (uri == null) return;
    try {
      await widget.store.setPosition(uri, await _preview.topLine());
    } catch (_) {}
  }

  Future<void> _onLink(String href) async {
    switch (LinkTarget.of(href)) {
      case ExternalLink(:final url):
        unawaited(widget.gateway.openUrl(url));
      case MarkdownLink(:final path):
        String? resolved;
        try {
          resolved = await widget.gateway.resolveRelative(
            baseUri: _reader.uri,
            relativePath: path,
          );
        } catch (_) {}
        if (resolved == null) return _toast('Could not find "$path".');
        await _opening.open(resolved, fromLink: true);
      case UnsupportedLink(:final path):
        _toast('Could not find "$path".');
    }
  }

  // ---- preview events -----------------------------------------------------------------------

  Future<void> _onCopy(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      _toast('Copied');
    } catch (_) {
      _toast('Could not copy.');
    }
  }

  void _onPreviewScroll(PreviewScroll dir) {
    final hide = dir == PreviewScroll.down && _reader.hasDocument;
    if (hide != _barsHidden) setState(() => _barsHidden = hide);
  }

  void _revealBars() {
    if (_barsHidden) setState(() => _barsHidden = false);
  }

  // ---- images -------------------------------------------------------------------------------

  Future<void> _onImageRequests(List<String> srcs) async {
    final generation = _reader.generation;
    final pending = _images.pending(srcs);
    if (pending.isEmpty) return;
    final unresolved = <String>[];
    final found = await _images.resolve(
      pending,
      baseUri: _reader.uri,
      unresolved: unresolved,
    );
    if (generation != _reader.generation || !mounted) return;
    if (found.isNotEmpty) {
      final added = _images.addAll(found);
      if (added.isNotEmpty) await _preview.setImages(added);
    }
    if (unresolved.isNotEmpty &&
        _reader.uri != null &&
        _images.takeFolderPrompt()) {
      _toast(
        'Some images could not be loaded.',
        action: SnackBarAction(
          label: 'Allow folder',
          onPressed: () => _allowFolder(unresolved),
        ),
      );
    }
  }

  /// Images next to a document opened from another app need access to its folder.
  Future<void> _allowFolder(List<String> srcs) async {
    final generation = _reader.generation;
    try {
      final uri = _reader.uri;
      final hint = uri == null
          ? null
          : await widget.gateway.parentFolderHint(uri);
      final ref = await widget.gateway.pickFolder(initialUri: hint);
      if (ref == null) return;
      final found = await _images.resolve(srcs, baseUri: _reader.uri);
      if (generation != _reader.generation || found.isEmpty) return;
      final added = _images.addAll(found);
      if (added.isNotEmpty) await _preview.setImages(added);
    } catch (_) {
      _toast('Could not open the folder picker. Try again.');
    }
  }

  // ---- menu ---------------------------------------------------------------------------------

  Future<void> _openFile() => _opening.openPicked(widget.gateway.openDocument);

  Future<void> _onMenu(MenuAction action) async {
    _revealBars();
    switch (action) {
      case MenuAction.open:
        await _openFile();
      case MenuAction.recent:
        final ref = await pickRecent(context, widget.store.recent);
        if (ref != null) await _opening.open(ref.uri);
      case MenuAction.share:
        try {
          await widget.gateway.share(
            uri: _reader.uri,
            text: _reader.text,
            name: _reader.name,
          );
        } catch (_) {
          _toast('Could not share the document.');
        }
      case MenuAction.about:
        await showAboutMomo(
          context,
          version: widget.gateway.appVersion(),
          onOpenUrl: widget.gateway.openUrl,
        );
      case MenuAction.theme:
        final before = Appearance.of(context);
        final choice = await pickAppearance(
          context,
          onPreview: widget.onAppearancePreview,
        );
        if (choice != null) {
          widget.onAppearanceChanged(choice);
        } else {
          widget.onAppearancePreview((
            theme: before.theme,
            font: before.font,
            style: before.style,
            textScale: before.textScale,
          ));
        }
    }
  }

  // ---- search -------------------------------------------------------------------------------

  void _openSearch() {
    _revealBars();
    setState(() => _findOpen = true);
    _findFocus.requestFocus();
    if (_findController.text.isNotEmpty) _search.run(_findController.text);
  }

  void _closeFind() {
    if (!_findOpen) return;
    _search.clear();
    _findFocus.unfocus();
    setState(() => _findOpen = false);
  }

  // ---- build --------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final t = a.theme;
    // The page style decides whether bars are a tonal step or the page itself, and ruled.
    final barColor = a.style.barMatchesPage ? t.background : t.bar;
    final rule = BorderSide(color: t.divider);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_findOpen) return _closeFind();
        if (_reader.canGoBack) return _opening.goBack();
        await _rememberPosition();
        await SystemNavigator.pop();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value:
            (t.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                .copyWith(
                  statusBarColor: barColor,
                  systemNavigationBarColor: t.background,
                ),
        child: Scaffold(
          backgroundColor: t.background,
          body: Column(
            children: [
              Container(
                key: a.style.barRule ? const Key('bar-rule') : null,
                decoration: BoxDecoration(
                  color: barColor,
                  border: a.style.barRule ? Border(bottom: rule) : null,
                ),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      CollapsibleBar(
                        hidden: _barsHidden,
                        child: TopBar(
                          fileName: _reader.hasDocument
                              ? _reader.name
                              : 'Momo Lite',
                          canShare: _reader.hasDocument,
                          onSearch: _openSearch,
                          onMenu: _onMenu,
                        ),
                      ),
                      if (_findOpen)
                        CollapsibleBar(
                          hidden: _barsHidden,
                          // Only the bar follows the hit count, not the whole page.
                          child: ListenableBuilder(
                            listenable: Listenable.merge([
                              _search.status,
                              _findController,
                            ]),
                            builder: (context, _) => FindBar(
                              controller: _findController,
                              focusNode: _findFocus,
                              current: _search.status.value.current,
                              total: _search.status.value.total,
                              onChanged: _search.run,
                              onStep: _search.step,
                              onClose: _closeFind,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  // The preview stays mounted under the welcome screen, so the page is
                  // warm by the time the first document opens.
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _preview.buildView(context),
                      if (!_reader.hasDocument) _Welcome(onOpen: _openFile),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the screen shows before any document is open.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final t = a.theme;
    return ColoredBox(
      key: const Key('welcome'),
      color: t.background,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding(context)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Read Markdown with its images and math.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: a.font.ui,
                  fontSize: 15,
                  color: t.muted,
                ),
              ),
              const SizedBox(height: 20),
              momoPrimaryButton(label: 'Open file', onPressed: onOpen),
            ],
          ),
        ),
      ),
    );
  }
}
