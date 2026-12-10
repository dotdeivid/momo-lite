import 'dart:typed_data';

import 'models.dart';

/// What other apps hand to Momo: "Open with" URIs and "Share" texts.
abstract interface class AppInbox {
  /// URI the app was launched with through "Open with", consumed once.
  Future<String?> initialUri();

  /// Stream of URIs received through "Open with" while the app is running.
  Stream<String> get openedUris;

  /// Text the app was launched with through "Share", consumed once.
  Future<SharedText?> initialSharedText();

  Stream<SharedText> get sharedTexts;
}

/// Reading documents and the files they point to (Storage Access Framework).
abstract interface class DocumentFiles {
  /// System picker; `null` when the user cancels.
  Future<DocumentFile?> openDocument();

  Future<DocumentFile> readDocument(String uri);

  /// Resolves [relativePath] against [baseUri]'s folder.
  Future<String?> resolveRelative({
    String? baseUri,
    required String relativePath,
  });

  /// Raw bytes and mime type of the image at [uri].
  Future<ImageBytes> readImage(String uri);

  /// System folder picker, used to grant access to a document's images. `null` when
  /// cancelled.
  Future<DocumentRef?> pickFolder({String? initialUri});

  /// Initial URI for [pickFolder] pointing at [uri]'s parent folder.
  Future<String?> parentFolderHint(String uri);
}

/// Android services around the document: share, URLs, screen and app info.
abstract interface class SystemServices {
  Future<bool> openUrl(String url);

  Future<void> setKeepScreenOn(bool on);

  /// Shares the file at [uri] or, when null, the plain [text].
  Future<void> share({String? uri, required String text, required String name});

  /// Version of the installed app (shown in About).
  Future<AppVersion> appVersion();
}

/// Port to the Android side, as one object. Code that needs only part of it depends on
/// the narrower interface, so fakes stay small.
abstract interface class PlatformGateway
    implements AppInbox, DocumentFiles, SystemServices {}

/// An image read from storage.
typedef ImageBytes = ({Uint8List bytes, String mime});
