# Releasing Momo Lite

Every Momo Lite build that you install must be signed with the **same release key**. Android
refuses to install an update signed with a different key; the only way out is uninstalling,
which deletes recent files and settings. A release build stops when the release key is
missing: the debug key is different on every machine and anyone could sign with one.

Release builds are also hardened:

- Dart code is obfuscated (`--obfuscate --split-debug-info`). The symbols are kept as a
  private workflow artifact (`symbols-<tag>`, 90 days); keep a copy of each release's
  symbols to read crash stack traces with `flutter symbolize`.
- R8 shrinks and obfuscates the Kotlin side and drops unused resources
  (`isMinifyEnabled`, `isShrinkResources` in `android/app/build.gradle.kts`).

## 1. Create the release key (once)

Run this on your computer, outside the repository, and choose two passwords when asked:

```sh
keytool -genkeypair -v \
  -keystore ~/momo-lite-release.jks \
  -storetype PKCS12 \
  -alias momo-lite \
  -keyalg RSA -keysize 4096 \
  -validity 10000
```

Back up **both** `~/momo-lite-release.jks` and the passwords somewhere safe outside this computer
(a password manager is ideal). If the key is lost, the installed app can never be updated
again; if it leaks, someone else could sign "updates" of Momo Lite. Use a different key from Momo's.

## 2. Local release builds

Create `android/key.properties` (ignored by git, never commit it):

```properties
storeFile=/Users/<you>/momo-lite-release.jks
storePassword=<keystore password>
keyAlias=momo-lite
keyPassword=<key password>
```

Then this signs with the release key and obfuscates like CI does:

```sh
flutter build apk --release --split-per-abi --target-platform android-arm64 \
  --obfuscate --split-debug-info=build/symbols --extra-gen-snapshot-options=--strip
```

Check it with:

```sh
apksigner verify --print-certs build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

The certificate must not say `CN=Android Debug`.

## 3. CI and GitHub releases

Add four repository secrets (Settings → Secrets and variables → Actions), or with `gh`:

```sh
base64 -i ~/momo-lite-release.jks | gh secret set MOMO_KEYSTORE_BASE64
gh secret set MOMO_KEYSTORE_PASSWORD   # prompts for the value
gh secret set MOMO_KEY_ALIAS --body momo-lite
gh secret set MOMO_KEY_PASSWORD        # prompts for the value
```

- **CI** (`ci.yml`) builds the APK artifact only when the secrets exist; pull requests from
  forks get no secrets and run format, analyze and tests only.
- **Release** (`release.yml`) refuses to build without the secrets, so a published release is
  always installable over the previous one.

## 4. Cutting a release

1. On `develop`, bump `version:` in `pubspec.yaml` (`1.1.0`: CI computes an always-growing
   `versionCode` automatically from epoch minutes, so every RC installs over the previous one).
2. Merge `develop` (or a `hotfix/*` branch) into `main`. The **Release candidate**
   workflow publishes a signed pre-release `v1.1.0-1` with
   `momo-lite-v1.1.0-1-arm64.apk`. Each later merge of the same version adds `-2`,
   `-3`… If that version was already released, the workflow fails and asks for a bump.
3. Install the candidate and test it.
4. Promote it: **Actions → Promote release candidate → Run workflow** (or
   `gh workflow run promote.yml`). It publishes `v1.1.0` at the candidate's commit with
   the same APK, marked as the latest release. To promote an older candidate, type its
   tag in the "candidate" field.

Publishing a release by hand still works: pushing a `v*` tag triggers `release.yml`,
which builds the signed APK and creates the GitHub release automatically.

The first install signed with the release key replaces a debug-signed install only after
uninstalling the debug one. From then on, updates install in place.
