import 'package:material_ui/material_ui.dart';

import '../platform/platform_gateway.dart';
import '../preview/preview_controller.dart';
import '../storage/settings_store.dart';
import '../theme/momo_theme.dart';
import '../ui/dialogs.dart' show AppearanceChoice;
import '../ui/home_page.dart';
import 'licenses.dart';

/// Root widget: owns the appearance and wires the platform, storage and preview ports.
class MomoApp extends StatefulWidget {
  const MomoApp({
    super.key,
    required this.gateway,
    required this.store,
    required this.preview,
  });

  final PlatformGateway gateway;
  final SettingsStore store;
  final PreviewController preview;

  @override
  State<MomoApp> createState() => _MomoAppState();
}

class _MomoAppState extends State<MomoApp> {
  @override
  void initState() {
    super.initState();
    registerBundledLicenses();
  }

  late MomoTheme _theme = themeById(widget.store.themeId);
  late MomoFont _font = fontById(widget.store.fontId);
  late MomoStyle _style = styleById(widget.store.styleId);
  late double _textScale = clampTextScale(widget.store.textScale ?? 1.0);

  /// Applies an appearance live without persisting it (theme dialog preview).
  void _previewAppearance(AppearanceChoice choice) {
    setState(() {
      _theme = choice.theme;
      _font = choice.font;
      _style = choice.style;
      _textScale = choice.textScale;
    });
  }

  void _setAppearance(AppearanceChoice choice) {
    _previewAppearance(choice);
    widget.store.saveAppearance(
      themeId: choice.theme.id,
      fontId: choice.font.id,
      styleId: choice.style.id,
      textScale: choice.textScale,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Appearance(
      theme: _theme,
      font: _font,
      style: _style,
      textScale: _textScale,
      child: MaterialApp(
        title: 'Momo Lite',
        debugShowCheckedModeBanner: false,
        theme: buildMaterialTheme(_theme, _font),
        // Re-provide the appearance below the Navigator so dialogs see it too.
        builder: (context, child) => Appearance(
          theme: _theme,
          font: _font,
          style: _style,
          textScale: _textScale,
          child: child!,
        ),
        home: HomePage(
          gateway: widget.gateway,
          store: widget.store,
          preview: widget.preview,
          onAppearanceChanged: _setAppearance,
          onAppearancePreview: _previewAppearance,
        ),
      ),
    );
  }
}
