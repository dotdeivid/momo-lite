// The theme dialog: palette, font, page style and text size, previewed live.
part of '../dialogs.dart';

typedef AppearanceChoice = ({
  MomoTheme theme,
  MomoFont font,
  MomoStyle style,
  double textScale,
});

typedef AppearancePreview = void Function(AppearanceChoice choice);

/// Theme dialog: every change repaints the whole app through [onPreview];
/// returns the choice on Save, `null` when dismissed (caller restores the old look).
Future<AppearanceChoice?> pickAppearance(
  BuildContext context, {
  required AppearancePreview onPreview,
}) {
  final a = Appearance.of(context);
  return showMomoDialog<AppearanceChoice>(
    context,
    (_) => _ThemeDialog(
      initial: (
        theme: a.theme,
        font: a.font,
        style: a.style,
        textScale: a.textScale,
      ),
      onPreview: onPreview,
    ),
  );
}

class _ThemeDialog extends StatefulWidget {
  const _ThemeDialog({required this.initial, required this.onPreview});

  final AppearanceChoice initial;
  final AppearancePreview onPreview;

  @override
  State<_ThemeDialog> createState() => _ThemeDialogState();
}

class _ThemeDialogState extends State<_ThemeDialog> {
  late MomoTheme _theme = widget.initial.theme;
  late MomoFont _font = widget.initial.font;
  late MomoStyle _style = widget.initial.style;
  late double _textScale = widget.initial.textScale;

  AppearanceChoice get _choice =>
      (theme: _theme, font: _font, style: _style, textScale: _textScale);

  void _stepTextScale(int direction) => _select(
    textScale: clampTextScale(_textScale + direction * textScaleStep),
  );

  void _cycleFont(int delta) {
    final i = momoFonts.indexOf(_font);
    _select(font: momoFonts[(i + delta) % momoFonts.length]);
  }

  void _select({
    MomoTheme? theme,
    MomoFont? font,
    MomoStyle? style,
    double? textScale,
  }) {
    setState(() {
      _theme = theme ?? _theme;
      _font = font ?? _font;
      _style = style ?? _style;
      _textScale = textScale ?? _textScale;
    });
    widget.onPreview(_choice);
  }

  /// Compact 40px icon button, so the font and text size groups fit side by side on phones.
  Widget _stepButton({
    Key? key,
    required String tooltip,
    required IconData icon,
    required MomoTheme color,
    required VoidCallback? onPressed,
  }) => IconButton(
    key: key,
    tooltip: tooltip,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
    // Material pads icon buttons to a 48px tap target; 40px still meets touch guidance.
    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    icon: Icon(icon, color: color.text, size: 22),
    disabledColor: color.disabled,
  );

  @override
  Widget build(BuildContext context) {
    // The app (and this dialog) already repaint live with the previewed appearance.
    final t = Appearance.of(context).theme;
    final label = TextStyle(fontFamily: _font.ui, fontSize: 13, color: t.text);
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final chipWidth = wide ? 200.0 : 132.0;

    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Font and text size side by side, each with its label above. Wrap only moves
        // the size below the font on a screen too narrow for both.
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Font', style: label),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _stepButton(
                      key: const Key('font-prev'),
                      tooltip: 'Previous font',
                      icon: Icons.chevron_left,
                      color: t,
                      onPressed: () => _cycleFont(-1),
                    ),
                    SizedBox(
                      width: 96,
                      child: Text(
                        _font.label,
                        key: const Key('font-name'),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: _font.preview,
                          fontSize: 19,
                          color: t.text,
                        ),
                      ),
                    ),
                    _stepButton(
                      key: const Key('font-next'),
                      tooltip: 'Next font',
                      icon: Icons.chevron_right,
                      color: t,
                      onPressed: () => _cycleFont(1),
                    ),
                  ],
                ),
              ],
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Text size', style: label),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _stepButton(
                      tooltip: 'Smaller text',
                      icon: Icons.text_decrease,
                      color: t,
                      onPressed: _textScale <= minTextScale
                          ? null
                          : () => _stepTextScale(-1),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${(_textScale * 100).round()} %',
                        key: const Key('text-size'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: _font.ui,
                          fontSize: 14,
                          color: t.text,
                        ),
                      ),
                    ),
                    _stepButton(
                      tooltip: 'Larger text',
                      icon: Icons.text_increase,
                      color: t,
                      onPressed: _textScale >= maxTextScale
                          ? null
                          : () => _stepTextScale(1),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('Colors', style: label),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in momoThemes)
              _OptionChip(
                key: Key('theme-${option.id}'),
                label: option.label,
                selected: option == _theme,
                background: option.background,
                foreground: option.text,
                outline: t.text,
                family: _font.ui,
                width: chipWidth,
                onTap: () => _select(theme: option),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Style', style: label),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Same 12px corners as the palette chips; each label uses its own reading face.
            for (final option in momoStyles)
              _OptionChip(
                key: Key('style-${option.id}'),
                label: option.label,
                selected: option == _style,
                background: t.background,
                foreground: t.text,
                outline: t.text,
                border: t.divider,
                family: option.readingFamily(_font),
                width: chipWidth,
                onTap: () => _select(style: option),
              ),
          ],
        ),
      ],
    );

    final save = _PrimaryButton(
      key: const Key('theme-save'),
      label: 'Save',
      theme: t,
      height: 44,
      onPressed: () => Navigator.of(context).pop(_choice),
    );

    return MomoCard(
      maxWidth: 900,
      theme: t,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Theme', style: _title(context, t))),
                _CloseButton(color: t.text),
              ],
            ),
            controls,
            const SizedBox(height: 20),
            Padding(padding: const EdgeInsets.only(right: 8), child: save),
          ],
        ),
      ),
    );
  }
}

/// Selectable chip of the theme dialog (palettes and page styles).
class _OptionChip extends StatelessWidget {
  const _OptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.background,
    required this.foreground,
    required this.outline,
    this.border,
    required this.family,
    required this.width,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color background;
  final Color foreground;

  /// Stroke of the selected chip.
  final Color outline;

  /// Hairline of unselected chips that sit on the card's own color.
  final Color? border;
  final String family;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: width,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
            border: selected
                ? Border.all(color: outline, width: 2)
                : Border.all(
                    color: border ?? Colors.transparent,
                    width: border == null ? 2 : 1,
                  ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: family,
              fontSize: 14,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}
