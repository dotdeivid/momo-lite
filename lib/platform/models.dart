/// Data passed between the app and the Android side.
library;

/// A document read from device storage.
class DocumentFile {
  const DocumentFile({
    required this.uri,
    required this.name,
    required this.text,
  });

  final String uri;
  final String name;
  final String text;
}

/// Reference to a document without its content.
class DocumentRef {
  const DocumentRef({required this.uri, required this.name});

  final String uri;
  final String name;
}

/// The installed app's version, as Android reports it.
class AppVersion {
  const AppVersion({required this.name, required this.build});

  /// e.g. `1.0.0`.
  final String name;

  /// The build number (Android versionCode), e.g. `2`.
  final String build;
}

/// Text received through Android "Share → Momo Lite".
class SharedText {
  const SharedText({required this.text, this.name});

  final String text;
  final String? name;
}
