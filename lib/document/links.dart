/// What a link in the preview points to.
sealed class LinkTarget {
  const LinkTarget();

  /// Classifies [href]: web, mail and phone links leave the app; links to Markdown files
  /// open in Momo (relative to the current document); anything else is unsupported.
  factory LinkTarget.of(String href) {
    final uri = Uri.tryParse(href);
    if (uri != null &&
        uri.hasScheme &&
        const ['http', 'https', 'mailto', 'tel'].contains(uri.scheme)) {
      return ExternalLink(href);
    }
    final path = href.split('#').first.split('?').first;
    final lower = path.toLowerCase();
    return lower.endsWith('.md') || lower.endsWith('.markdown')
        ? MarkdownLink(path)
        : UnsupportedLink(path);
  }
}

class ExternalLink extends LinkTarget {
  const ExternalLink(this.url);
  final String url;
}

class MarkdownLink extends LinkTarget {
  const MarkdownLink(this.path);

  /// Relative path without the `#fragment` or `?query`.
  final String path;
}

class UnsupportedLink extends LinkTarget {
  const UnsupportedLink(this.path);
  final String path;
}
