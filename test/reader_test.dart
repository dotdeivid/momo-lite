import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momo_lite/platform/platform_gateway.dart';
import 'package:momo_lite/preview/preview_controller.dart';
import 'package:momo_lite/theme/momo_theme.dart';
import 'package:momo_lite/ui/chrome.dart';
import 'package:momo_lite/ui/dialogs.dart';

import 'support/fakes.dart';

const _notes = 'content://docs/notes/guide.md';
const _next = 'content://docs/notes/next.md';

void _documents(FakeGateway g) {
  g.files[_notes] = mdFile(_notes, '# Guide\n\nSee [next](next.md).');
  g.files[_next] = mdFile(_next, '# Next');
}

void main() {
  testWidgets('opens documents from the picker, intents, links and shares', (
    tester,
  ) async {
    final (gateway, preview, sp) = await pumpApp(tester, setup: _documents);

    // Nothing open yet: the welcome screen offers the picker.
    expect(find.byKey(const Key('welcome')), findsOneWidget);
    gateway.pickOnOpen = _notes;
    await tester.tap(find.text('Open file'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('welcome')), findsNothing);
    expectOpenDocument(tester, 'guide.md');
    expect(preview.rendered.last, '# Guide\n\nSee [next](next.md).');
    expect(sp.getString('last_uri'), _notes);
    expect(gateway.keepScreenOn.last, isTrue);

    // A relative Markdown link opens in place; Back returns to the guide.
    preview.tapLink('next.md');
    await tester.pumpAndSettle();
    expectOpenDocument(tester, 'next.md');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expectOpenDocument(tester, 'guide.md');

    // Web links leave the app.
    preview.tapLink('https://example.com');
    await tester.pumpAndSettle();
    expect(gateway.openedUrls, ['https://example.com']);

    // "Open with" while running, then Recent lists both, newest first.
    gateway.emitOpen(_next);
    await tester.pumpAndSettle();
    expectOpenDocument(tester, 'next.md');
    await chooseMenu(tester, 'Recent');
    final names = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(MomoCard),
            matching: find.textContaining('.md'),
          ),
        )
        .map((t) => t.data);
    expect(names, ['next.md', 'guide.md']);

    // A recent file deleted elsewhere: a toast, and it leaves the list.
    gateway.files.remove(_notes);
    await tester.tap(find.text('guide.md').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not open the file. It may have been moved or deleted.'),
      findsOneWidget,
    );
    expectOpenDocument(tester, 'next.md');
    expect(sp.getString('recent'), isNot(contains(_notes)));
    await tester.pump(kSnackbarGone);

    // Shared text is shown but not remembered as the last file.
    gateway.emitShared(const SharedText(text: '# Shared', name: 'Clip'));
    await tester.pumpAndSettle();
    expectOpenDocument(tester, 'Clip');
    expect(preview.rendered.last, '# Shared');
    expect(sp.getString('last_uri'), isNull);
  });

  testWidgets('relaunch reopens the last document at its reading position', (
    tester,
  ) async {
    for (final (launched, expected) in [
      (null, 'guide.md'),
      (_next, 'next.md'),
      ('content://docs/gone.md', 'guide.md'),
    ]) {
      final (gateway, preview, _) = await pumpApp(
        tester,
        prefs: {'last_uri': _notes, 'positions': '{"$_notes":12}'},
        setup: (g) {
          _documents(g);
          g.initial = launched;
        },
      );
      expectOpenDocument(tester, expected);
      if (expected == 'guide.md') expect(preview.scrolled.last, 12);
      expect(gateway.readImageCalls, isEmpty);
    }

    // A last document that is gone leaves the welcome screen.
    await pumpApp(tester, prefs: {'last_uri': 'content://docs/gone.md'});
    expect(find.byKey(const Key('welcome')), findsOneWidget);
  });

  testWidgets('relative images load once; a folder grant recovers the rest', (
    tester,
  ) async {
    const shown = 'content://docs/notes/a.png';
    const locked = 'content://docs/notes/b.png';
    final (gateway, preview, _) = await pumpApp(
      tester,
      prefs: {'last_uri': _notes},
      setup: (g) {
        _documents(g);
        g.images[shown] = Uint8List.fromList([1]);
        g.images[locked] = Uint8List.fromList([2]);
        g.needsGrant.add(locked);
        g.pickedFolder = 'content://docs/notes';
      },
    );

    preview.requestImages(['a.png', 'b.png']);
    await tester.pumpAndSettle();
    expect(preview.imageBatches.single.keys, ['a.png']);
    expect(find.text('Some images could not be loaded.'), findsOneWidget);

    // Asked again after a re-render: nothing is read twice.
    preview.requestImages(['a.png']);
    await tester.pumpAndSettle();
    expect(gateway.readImageCalls, [shown]);

    await tester.tap(find.text('Allow folder'));
    await tester.pumpAndSettle();
    expect(preview.imageBatches.last.keys, ['b.png']);
    expect(gateway.readImageCalls, [shown, locked]);
  });

  testWidgets('search, share and copy act on the open document', (
    tester,
  ) async {
    final (gateway, preview, _) = await pumpApp(
      tester,
      prefs: {'last_uri': _notes},
      setup: _documents,
    );
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('find-field')), 'next');
    preview.reportHits(1, 2);
    await tester.pump();
    expect(preview.searches.last, 'next');
    expect(find.text('1/2'), findsOneWidget);
    await tester.binding.handlePopRoute(); // Back closes the search first.
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-field')), findsNothing);
    expect(preview.searches.last, '');

    await chooseMenu(tester, 'Share');
    expect(gateway.shared.single.uri, _notes);

    preview.copyCode('print(1)');
    await tester.pumpAndSettle();
    expect(copied, ['print(1)']);
    expect(find.text('Copied'), findsOneWidget);

    // Scrolling down hides the bars; scrolling up brings them back.
    bool barHidden() => tester
        .widget<CollapsibleBar>(
          find.ancestor(
            of: find.byKey(const Key('file-name')),
            matching: find.byType(CollapsibleBar),
          ),
        )
        .hidden;
    preview.scroll(PreviewScroll.down);
    await tester.pumpAndSettle();
    expect(barHidden(), isTrue);
    preview.scroll(PreviewScroll.up);
    await tester.pumpAndSettle();
    expect(barHidden(), isFalse);
  });

  testWidgets('theme dialog previews live and persists only on Save', (
    tester,
  ) async {
    final (_, preview, sp) = await pumpApp(tester);
    Color background() =>
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;

    await chooseMenu(tester, 'Theme');
    await tester.tap(find.byKey(const Key('theme-graphite')));
    await tester.tap(find.byKey(const Key('font-next')));
    await tester.pump();
    expect(background(), graphiteTheme.background);

    // Closing discards the choice and restores the previous look.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(sp.getString('theme'), isNull);
    expect(background(), paperTheme.background);

    await chooseMenu(tester, 'Theme');
    await tester.tap(find.byKey(const Key('theme-graphite')));
    await tester.tap(find.byKey(const Key('font-next')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('theme-save')));
    await tester.pumpAndSettle();
    expect(sp.getString('theme'), 'graphite');
    expect(sp.getString('font'), 'nunito');
    expect(
      preview.lastTheme,
      previewThemeScript(graphiteTheme, fontById('nunito')),
    );
  });
}
