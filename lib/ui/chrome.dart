import 'package:material_ui/material_ui.dart';

import '../theme/momo_theme.dart';

/// Overflow menu actions, in menu order; [_groups] adds the dividers.
enum MenuAction { open, recent, share, theme, about }

const _menuLabels = {
  MenuAction.open: 'Open file',
  MenuAction.recent: 'Recent',
  MenuAction.share: 'Share',
  MenuAction.theme: 'Theme',
  MenuAction.about: 'About Momo Lite',
};

/// Menu groups, separated by dividers: documents, this file, appearance.
const _groups = [
  [MenuAction.open, MenuAction.recent],
  [MenuAction.share],
  [MenuAction.theme, MenuAction.about],
];

bool isPhone(BuildContext context) =>
    MediaQuery.sizeOf(context).shortestSide < 600;

/// Horizontal padding shared by the bars and the page content.
const double kSidePadding = 48;
const double kNarrowSidePadding = 20;

double sidePadding(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 600 ? kNarrowSidePadding : kSidePadding;

/// File name, then Search and the overflow menu.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.fileName,
    required this.canShare,
    required this.onSearch,
    required this.onMenu,
  });

  final String fileName;

  /// Whether there is a document to share (and to search).
  final bool canShare;
  final VoidCallback onSearch;
  final ValueChanged<MenuAction> onMenu;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final t = a.theme;
    Text label(String text) => Text(
      text,
      style: TextStyle(
        fontFamily: a.font.id == 'system' ? null : a.font.ui,
        color: t.text,
        fontSize: 14,
      ),
    );
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(width: sidePadding(context)),
          Expanded(
            child: Text(
              fileName,
              key: const Key('file-name'),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: a.font.ui,
                fontSize: 13,
                color: a.style.inkLabels ? t.text : t.muted,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Search',
            onPressed: canShare ? onSearch : null,
            icon: const Icon(Icons.search, size: 22),
            color: t.muted,
            disabledColor: t.disabled,
          ),
          PopupMenuButton<MenuAction>(
            key: const Key('menu'),
            tooltip: 'Menu',
            icon: Icon(Icons.more_vert, color: t.text, size: 22),
            onSelected: onMenu,
            position: PopupMenuPosition.under,
            itemBuilder: (context) => [
              for (final (i, group) in _groups.indexed) ...[
                if (i > 0) const PopupMenuDivider(height: 9),
                for (final action in group)
                  PopupMenuItem(
                    value: action,
                    height: 48,
                    enabled: action != MenuAction.share || canShare,
                    child: label(_menuLabels[action]!),
                  ),
              ],
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// In-document search: field, `current/total`, previous/next and close.
class FindBar extends StatelessWidget {
  const FindBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.current,
    required this.total,
    required this.onChanged,
    required this.onStep,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int current;
  final int total;
  final ValueChanged<String> onChanged;
  final ValueChanged<int> onStep;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final a = Appearance.of(context);
    final t = a.theme;
    final style = TextStyle(fontFamily: a.font.ui, fontSize: 14, color: t.text);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(width: sidePadding(context)),
          Icon(Icons.search, size: 18, color: t.muted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const Key('find-field'),
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: (_) => onStep(1),
              textInputAction: TextInputAction.search,
              style: style,
              cursorColor: t.text,
              decoration: InputDecoration.collapsed(
                hintText: 'Search',
                hintStyle: style.copyWith(color: t.muted),
              ),
            ),
          ),
          // No count until there is something to count.
          if (controller.text.isNotEmpty)
            Text(
              '$current/$total',
              key: const Key('find-count'),
              style: style.copyWith(fontSize: 13, color: t.text),
            ),
          const SizedBox(width: 12),
          IconButton(
            tooltip: 'Previous',
            onPressed: total > 0 ? () => onStep(-1) : null,
            icon: const Icon(Icons.chevron_left, size: 22),
            color: t.text,
            disabledColor: t.disabled,
          ),
          IconButton(
            tooltip: 'Next',
            onPressed: total > 0 ? () => onStep(1) : null,
            icon: const Icon(Icons.chevron_right, size: 22),
            color: t.text,
            disabledColor: t.disabled,
          ),
          IconButton(
            tooltip: 'Close search',
            onPressed: onClose,
            icon: Icon(Icons.close, size: 22, color: t.text),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// Slides a bar away (and back) with a ~150 ms animation while keeping it in the tree.
class CollapsibleBar extends StatelessWidget {
  const CollapsibleBar({super.key, required this.hidden, required this.child});

  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: hidden ? 0 : 1),
      duration: const Duration(milliseconds: 150),
      builder: (context, factor, child) => ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: factor,
          child: IgnorePointer(ignoring: hidden, child: child),
        ),
      ),
      child: child,
    );
  }
}
