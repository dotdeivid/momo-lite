// The About Momo Lite dialog.
part of '../dialogs.dart';

/// Where the author link points: the app's public repository.
const momoAuthorUrl = 'https://github.com/dotdeivid/momo-lite';

/// "About Momo Lite": name, version, one line, author and the open source licenses.
Future<void> showAboutMomo(
  BuildContext context, {
  required Future<AppVersion> version,
  required void Function(String url) onOpenUrl,
}) => showMomoDialog<void>(context, (context) {
  final a = Appearance.of(context);
  final t = a.theme;
  final muted = _body(context).copyWith(fontSize: 13, color: t.muted);
  return MomoCard(
    maxWidth: 480,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 12, 16),
      child: FutureBuilder<AppVersion>(
        future: version,
        builder: (context, snapshot) {
          final v = snapshot.data;
          final versionText = v == null ? '' : 'Version ${v.name} (${v.build})';
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Momo Lite', style: _title(context))),
                  const _CloseButton(),
                ],
              ),
              Text(versionText, key: const Key('about-version'), style: muted),
              const SizedBox(height: 16),
              Text('A quiet Markdown reader.', style: _body(context)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text('Made by ', style: muted),
                  InkWell(
                    onTap: () => onOpenUrl(momoAuthorUrl),
                    child: Text(
                      'dotdeivid',
                      style: muted.copyWith(
                        color: t.link,
                        decoration: TextDecoration.underline,
                        decorationColor: t.link,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _TextButton(
                  label: 'Open source licenses',
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: 'Momo Lite',
                    applicationVersion: v == null
                        ? null
                        : '${v.name} (${v.build})',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
});

// ---- Building blocks for feature modules ---------------------------------------------------------
