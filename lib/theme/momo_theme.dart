import 'package:material_ui/material_ui.dart';

/// Color tokens for one Momo palette, named after its color.
@immutable
class MomoTheme {
  const MomoTheme({
    required this.id,
    required this.label,
    required this.isDark,
    required this.background,
    required this.bar,
    required this.surface,
    required this.text,
    required this.muted,
    required this.disabled,
    required this.divider,
    required this.primary,
    required this.onPrimary,
    required this.quoteBar,
    required this.rule,
    required this.codeBackground,
    required this.link,
    required this.mark,
    required this.markActive,
    required this.selection,
    required this.error,
  });

  final String id;
  final String label;
  final bool isDark;
  final Color background;
  final Color bar;
  final Color surface;
  final Color text;
  final Color muted;
  final Color disabled;
  final Color divider;
  final Color primary;
  final Color onPrimary;
  final Color quoteBar;
  final Color rule;
  final Color codeBackground;
  final Color link;
  final Color mark;
  final Color markActive;
  final Color selection;

  /// Subtle, muted red for inline problems (never a filled alert).
  final Color error;

  Color get scrim => const Color(0x99000000);

  /// CSS variables consumed by `assets/preview/preview.css`.
  Map<String, String> get cssVariables => {
    '--bg': _hex(background),
    '--text': _hex(text),
    '--muted': _hex(muted),
    '--divider': _hex(divider),
    '--quote-bar': _hex(quoteBar),
    '--rule': _hex(rule),
    '--code-bg': _hex(codeBackground),
    '--link': _hex(link),
    '--mark': _hex(mark),
    '--mark-active': _hex(markActive),
    '--selection': _hex(selection),
  };

  static String _hex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  }
}

const paperTheme = MomoTheme(
  id: 'paper',
  label: 'Paper',
  isDark: false,
  background: Color(0xFFF3F2EE),
  bar: Color(0xFFECEBE7),
  surface: Color(0xFFECEBE6),
  text: Color(0xFF1F0A09),
  muted: Color(0xFF6C6763),
  disabled: Color(0xFFB9B4B0),
  divider: Color(0xFFD6D1CE),
  primary: Color(0xFF1F0A09),
  onPrimary: Color(0xFFFFFFFF),
  quoteBar: Color(0xFFDDD9D6),
  rule: Color(0xFFB4B0AD),
  codeBackground: Color(0xFFE6E4DE),
  link: Color(0xFF5B3A2E),
  mark: Color(0xFFF2D98B),
  markActive: Color(0xFFE8A33D),
  selection: Color(0xFFD9CFC4),
  error: Color(0xFF9C4A3E),
);

const graphiteTheme = MomoTheme(
  id: 'graphite',
  label: 'Graphite',
  isDark: true,
  background: Color(0xFF3C3934),
  bar: Color(0xFF35322D),
  surface: Color(0xFF34312C),
  text: Color(0xFFE8E1D6),
  muted: Color(0xFFABA59C),
  disabled: Color(0xFF6E6860),
  divider: Color(0xFF55514A),
  primary: Color(0xFFE5DBCF),
  onPrimary: Color(0xFF2A2723),
  quoteBar: Color(0xFF5E5951),
  rule: Color(0xFF6E6860),
  codeBackground: Color(0xFF34312C),
  link: Color(0xFFE5C9A8),
  mark: Color(0xFF7A6630),
  markActive: Color(0xFFB8862E),
  selection: Color(0xFF5E5951),
  error: Color(0xFFE0907F),
);

const beigeTheme = MomoTheme(
  id: 'beige',
  label: 'Beige',
  isDark: false,
  background: Color(0xFFE5D9CB),
  bar: Color(0xFFDED2C4),
  surface: Color(0xFFE0D5C6),
  text: Color(0xFF4A3B30),
  muted: Color(0xFF62574E),
  disabled: Color(0xFFB5A797),
  divider: Color(0xFFC9BBAB),
  primary: Color(0xFF614E40),
  onPrimary: Color(0xFFF3EADF),
  quoteBar: Color(0xFFCDBFAF),
  rule: Color(0xFFAE9F8E),
  codeBackground: Color(0xFFDCCFBF),
  link: Color(0xFF6E4A33),
  mark: Color(0xFFEAC97A),
  markActive: Color(0xFFD9963A),
  selection: Color(0xFFCDBBA6),
  error: Color(0xFF8E4434),
);

const darkTheme = MomoTheme(
  id: 'dark',
  label: 'Dark',
  isDark: true,
  background: Color(0xFF000000),
  bar: Color(0xFF0A0A0A),
  surface: Color(0xFF0B0B0D),
  text: Color(0xFFE9E8E3),
  muted: Color(0xFF8A8A86),
  disabled: Color(0xFF4A4A48),
  divider: Color(0xFF2A2A28),
  primary: Color(0xFFE9E8E3),
  onPrimary: Color(0xFF000000),
  quoteBar: Color(0xFF3A3A38),
  rule: Color(0xFF4A4A48),
  codeBackground: Color(0xFF151515),
  link: Color(0xFFD8CFC2),
  mark: Color(0xFF6B5A24),
  markActive: Color(0xFFB8862E),
  selection: Color(0xFF3A3A38),
  error: Color(0xFFD98A7E),
);

const momoThemes = [paperTheme, graphiteTheme, beigeTheme, darkTheme];

/// The palette saved as [id] (`paper`, `graphite`, `beige` or `dark`); Paper otherwise.
MomoTheme themeById(String? id) =>
    momoThemes.firstWhere((t) => t.id == id, orElse: () => paperTheme);

/// A selectable font. `System` uses a monospace UI with a serif preview.
@immutable
class MomoFont {
  const MomoFont({
    required this.id,
    required this.label,
    required this.ui,
    required this.preview,
  });

  final String id;
  final String label;

  /// Family for the UI chrome.
  final String ui;

  /// Family for the rendered preview (body and headings).
  final String preview;
}

const monoFamily = 'NotoSansMono';

const momoFonts = [
  MomoFont(id: 'system', label: 'System', ui: monoFamily, preview: 'NotoSerif'),
  MomoFont(id: 'nunito', label: 'Nunito', ui: 'Nunito', preview: 'Nunito'),
  MomoFont(
    id: 'noto_serif',
    label: 'Noto Serif',
    ui: 'NotoSerif',
    preview: 'NotoSerif',
  ),
  MomoFont(id: 'lato', label: 'Lato', ui: 'Lato', preview: 'Lato'),
  MomoFont(id: 'oxanium', label: 'Oxanium', ui: 'Oxanium', preview: 'Oxanium'),
];

MomoFont fontById(String? id) =>
    momoFonts.firstWhere((f) => f.id == id, orElse: () => momoFonts.first);

/// How the page is composed: reading type, rules, corners, column width and bar separation.
///
/// Independent of the palette (colors) and the font; it never changes either, nor where
/// elements sit.
@immutable
class MomoStyle {
  const MomoStyle({
    required this.id,
    required this.label,
    required this.bodySize,
    required this.lineHeight,
    required this.monoReading,
    required this.h1Rule,
    required this.h2Rule,
    required this.h2Padding,
    required this.quoteStyle,
    required this.codeRadius,
    required this.contentMax,
    required this.cardRadius,
    required this.buttonRadius,
    required this.barRule,
    required this.barMatchesPage,
    required this.inkLabels,
  });

  final String id;
  final String label;

  /// Preview body size in px and line height.
  final double bodySize;
  final double lineHeight;

  /// Read in the monospace face when the font is System (a chosen font always wins).
  final bool monoReading;

  /// CSS border widths under H1 and H2, and the H2 padding that goes with its rule.
  final String h1Rule;
  final String h2Rule;
  final String h2Padding;

  /// `normal` or `italic` blockquotes.
  final String quoteStyle;
  final String codeRadius;

  /// Max width of the reading column (`none` = full width).
  final String contentMax;

  final double cardRadius;
  final double buttonRadius;

  /// A 1px rule separates the bars from the page.
  final bool barRule;

  /// Bars use the page color instead of the bar tone.
  final bool barMatchesPage;

  /// Chrome labels (file name) in ink instead of muted ink.
  final bool inkLabels;

  /// Reading family for [font] under this style.
  String readingFamily(MomoFont font) =>
      monoReading && font.id == 'system' ? monoFamily : font.preview;

  /// CSS variables consumed by `assets/preview/preview.css`.
  Map<String, String> get cssVariables => {
    '--body-size': '${bodySize}px',
    '--line-height': '$lineHeight',
    '--h1-rule': h1Rule,
    '--h2-rule': h2Rule,
    '--h2-pad': h2Padding,
    '--quote-style': quoteStyle,
    '--code-radius': codeRadius,
    '--content-max': contentMax,
  };
}

/// Today's look: full-width serif page, tonal bars, soft corners.
const quietPageStyle = MomoStyle(
  id: 'quiet',
  label: 'Quiet Page',
  bodySize: 17,
  lineHeight: 1.75,
  monoReading: false,
  h1Rule: '1px',
  h2Rule: '0',
  h2Padding: '0',
  quoteStyle: 'normal',
  codeRadius: '.6em',
  contentMax: 'none',
  cardRadius: 16,
  buttonRadius: 10,
  barRule: false,
  barMatchesPage: false,
  inkLabels: false,
);

/// A book on a desk: larger text in a centered column, ruled headings, italic quotes.
const readingDeskStyle = MomoStyle(
  id: 'desk',
  label: 'Reading Desk',
  bodySize: 18,
  lineHeight: 1.7,
  monoReading: false,
  h1Rule: '1px',
  h2Rule: '1px',
  h2Padding: '.3em',
  quoteStyle: 'italic',
  codeRadius: '.4em',
  contentMax: '40em',
  cardRadius: 12,
  buttonRadius: 8,
  barRule: true,
  barMatchesPage: false,
  inkLabels: false,
);

/// A typed sheet: monospace reading, a 72ch column, square corners, one flat surface.
const typewriterStyle = MomoStyle(
  id: 'typewriter',
  label: 'Typewriter',
  bodySize: 16,
  lineHeight: 1.65,
  monoReading: true,
  h1Rule: '0',
  h2Rule: '0',
  h2Padding: '0',
  quoteStyle: 'normal',
  codeRadius: '0',
  contentMax: '72ch',
  cardRadius: 4,
  buttonRadius: 4,
  barRule: true,
  barMatchesPage: true,
  inkLabels: true,
);

const momoStyles = [quietPageStyle, readingDeskStyle, typewriterStyle];

MomoStyle styleById(String? id) =>
    momoStyles.firstWhere((s) => s.id == id, orElse: () => quietPageStyle);

/// Active appearance (palette + font + page style), exposed to the widget tree.
class Appearance extends InheritedWidget {
  const Appearance({
    super.key,
    required this.theme,
    required this.font,
    this.style = quietPageStyle,
    this.textScale = 1.0,
    required super.child,
  });

  final MomoTheme theme;
  final MomoFont font;
  final MomoStyle style;

  /// Reading and editing text size (1.0 = 100 %); chrome keeps its size.
  final double textScale;

  static Appearance of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Appearance>()!;

  @override
  bool updateShouldNotify(Appearance old) =>
      old.theme != theme ||
      old.font != font ||
      old.style != style ||
      old.textScale != textScale;
}

/// Text size range and step (theme dialog stepper; pinching stays within the range).
const minTextScale = 0.8;
const maxTextScale = 1.6;
const textScaleStep = 0.1;

/// [scale] within range, rounded to 2 decimals so stored values stay tidy.
double clampTextScale(double scale) =>
    (scale.clamp(minTextScale, maxTextScale) * 100).round() / 100;

/// Builds the Material theme used by the app shell for a Momo theme + font.
ThemeData buildMaterialTheme(MomoTheme t, MomoFont f) {
  final scheme = ColorScheme(
    brightness: t.isDark ? Brightness.dark : Brightness.light,
    primary: t.primary,
    onPrimary: t.onPrimary,
    secondary: t.primary,
    onSecondary: t.onPrimary,
    error: const Color(0xFFB3261E),
    onError: Colors.white,
    surface: t.surface,
    onSurface: t.text,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: f.ui,
    scaffoldBackgroundColor: t.background,
    splashFactory: NoSplash.splashFactory,
    highlightColor: t.text.withValues(alpha: 0.06),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: t.text,
      selectionColor: t.selection,
      selectionHandleColor: t.text,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: t.surface,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      textStyle: TextStyle(fontFamily: f.ui, color: t.text, fontSize: 14),
    ),
    iconTheme: IconThemeData(color: t.text, size: 22),
  );
}
