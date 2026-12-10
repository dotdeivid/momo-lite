# Momo Lite

A free, minimal Markdown reader for Android, built with Flutter. It opens a `.md` file and shows it rendered, with its images and math.

- Preview rendered like VS Code: markdown-it with GFM tables, task lists and footnotes, KaTeX math, highlight.js code blocks, GitHub alerts and Obsidian callouts.
- Images next to the document load on their own; for a file opened from another app, "Allow folder" grants its folder once.
- Fully offline: remote images, video and audio are never loaded, so opening a note cannot trigger tracking requests. The app asks for no permissions.
- Open from the file picker, from "Open with" in any file manager, or share text to it. Relative links to other `.md` files open in place, and Back returns.
- Recent files and the reading position of each file are remembered.
- Search in the document, share it, copy code blocks.
- Four color palettes (Paper, Graphite, Beige, Dark), three page styles and five fonts.

Momo Lite is read only. Editing, workspaces, PDFs and GitHub import are in Momo.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run                      # on a connected Android device
```

Release builds need a release key; see [docs/RELEASE.md](docs/RELEASE.md).

CI (GitHub Actions) checks formatting, runs analyze and tests on every pull request. The APK is built and published only when `develop` is merged into `main` (see [docs/RELEASE.md](docs/RELEASE.md)).

## License

[MIT](LICENSE). The bundled open source components keep their own licenses, listed in the app under About › Open source licenses.
