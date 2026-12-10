// The recent files dialog.
part of '../dialogs.dart';

/// Returns the chosen recent file, or `null` when dismissed.
Future<DocumentRef?> pickRecent(
  BuildContext context,
  List<DocumentRef> recent,
) {
  return showMomoDialog<DocumentRef>(context, (context) {
    final a = Appearance.of(context);
    final t = a.theme;
    return MomoCard(
      maxWidth: 560,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Recent', style: _title(context))),
                const _CloseButton(),
              ],
            ),
            const SizedBox(height: 16),
            if (recent.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No recent files yet',
                      style: _body(context).copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Files you open will appear here.',
                      style: _body(context).copyWith(fontSize: 13),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final ref in recent)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => Navigator.of(context).pop(ref),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 4,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ref.name,
                                overflow: TextOverflow.ellipsis,
                                style: _body(context).copyWith(fontSize: 15),
                              ),
                              if (locationHint(ref.uri).isNotEmpty)
                                Text(
                                  locationHint(ref.uri),
                                  overflow: TextOverflow.ellipsis,
                                  style: _body(context)
                                      .copyWith(fontSize: 12, color: t.muted),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  });
}

/// Human readable folder for a SAF URI, e.g. `primary:Documents/Unidad 1.md` → `Documents`.
String locationHint(String uri) {
  final decoded = Uri.decodeComponent(uri);
  final colon = decoded.lastIndexOf(':');
  if (colon == -1) return '';
  final path = decoded.substring(colon + 1);
  final slash = path.lastIndexOf('/');
  return slash <= 0 ? '' : path.substring(0, slash);
}
