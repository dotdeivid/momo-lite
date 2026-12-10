/// Momo's dialogs: the shared card and buttons here, each family in its own part.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../platform/platform_gateway.dart';
import '../theme/momo_theme.dart';

part 'dialogs/about_dialog.dart';
part 'dialogs/recent_dialog.dart';
part 'dialogs/theme_dialog.dart';

/// Shows a Momo-styled dialog that inherits the current appearance.
Future<T?> showMomoDialog<T>(BuildContext context, WidgetBuilder builder) {
  final a = Appearance.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: a.theme.scrim,
    transitionDuration: const Duration(milliseconds: 140),
    // The route sits below MaterialApp.builder, so it sees the live appearance.
    pageBuilder: (context, _, _) => Builder(builder: builder),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// Rounded card used by every dialog.
class MomoCard extends StatelessWidget {
  const MomoCard({
    super.key,
    required this.maxWidth,
    required this.child,
    this.theme,
    this.alignment = Alignment.center,
  });

  final double maxWidth;
  final Widget child;

  /// Where the card sits in the space left free (top for dialogs whose list grows while
  /// typing, so it does not jump).
  final AlignmentGeometry alignment;

  /// Overrides the surface color (the theme dialog previews another theme).
  final MomoTheme? theme;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final t = theme ?? a.theme;
    // Dialogs are general routes, which do not move for the keyboard by themselves: keep
    // the card in the space above it (and clear of the status bar).
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Align(
          alignment: alignment,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Material(
                color: t.surface,
                borderRadius: BorderRadius.circular(a.style.cardRadius),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _title(BuildContext context, [MomoTheme? override]) {
  final a = Appearance.of(context);
  return TextStyle(
    fontFamily: a.font.ui,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: (override ?? a.theme).text,
  );
}

TextStyle _body(BuildContext context, [MomoTheme? override]) {
  final a = Appearance.of(context);
  return TextStyle(
    fontFamily: a.font.ui,
    fontSize: 14,
    height: 1.5,
    color: (override ?? a.theme).text,
  );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.theme,
    this.height = 48,
  });

  final String label;
  final VoidCallback onPressed;
  final MomoTheme? theme;
  final double height;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final t = theme ?? a.theme;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: t.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(a.style.buttonRadius),
          ),
          textStyle: TextStyle(
            fontFamily: a.font.ui,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

class _TextButton extends StatelessWidget {
  const _TextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: a.theme.text,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(a.style.buttonRadius),
          ),
          textStyle: TextStyle(fontFamily: a.font.ui, fontSize: 14),
        ),
        child: Text(label),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Close',
    onPressed: () => Navigator.of(context).pop(),
    icon: Icon(Icons.close, color: color ?? Appearance.of(context).theme.text),
  );
}

// ---- Clear -------------------------------------------------------------------------------------

/// Dialog title style, for dialogs that live in feature modules.
TextStyle momoTitleStyle(BuildContext context) => _title(context);

/// Dialog body style, for dialogs that live in feature modules.
TextStyle momoBodyStyle(BuildContext context) => _body(context);

/// Full-width primary button, for dialogs that live in feature modules.
Widget momoPrimaryButton({
  required String label,
  required VoidCallback onPressed,
}) => _PrimaryButton(label: label, onPressed: onPressed);

/// Full-width text button, for dialogs that live in feature modules.
Widget momoTextButton({
  required String label,
  required VoidCallback onPressed,
}) => _TextButton(label: label, onPressed: onPressed);
