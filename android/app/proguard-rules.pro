# R8 rules for release builds. Flutter and most plugins ship their own; these cover what
# is looked up by name at runtime and would otherwise be renamed or removed.

# shared_preferences_android calls its Kotlin classes through package:jni by their names
# (io/flutter/plugins/sharedpreferences/...) and ships no rules of its own. Without this,
# reading settings crashes the release app on launch.
-keep class io.flutter.plugins.sharedpreferences.** { *; }
