import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Licenses of what Momo bundles outside of Dart packages: the preview's JavaScript
/// libraries and the fonts. Texts are the projects' own files, in `assets/licenses/`.
const _bundled = <(List<String>, String)>[
  (['markdown-it'], 'markdown-it.txt'),
  (['markdown-it-footnote'], 'markdown-it-footnote.txt'),
  (['markdown-it-task-lists'], 'markdown-it-task-lists.txt'),
  (['markdown-it-texmath'], 'markdown-it-texmath.txt'),
  (['KaTeX'], 'katex.txt'),
  (['highlight.js'], 'highlight.js.txt'),
  (['DOMPurify'], 'dompurify.txt'),
  (['Noto Sans Mono'], 'font-notosansmono.txt'),
  (['Noto Serif'], 'font-notoserif.txt'),
  (['Nunito'], 'font-nunito.txt'),
  (['Lato'], 'font-lato.txt'),
  (['Oxanium'], 'font-oxanium.txt'),
];

bool _registered = false;

/// Adds the bundled licenses to Flutter's license page (once per process).
void registerBundledLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    for (final (packages, file) in _bundled) {
      yield LicenseEntryWithLineBreaks(
        packages,
        await rootBundle.loadString('assets/licenses/$file'),
      );
    }
  });
}
