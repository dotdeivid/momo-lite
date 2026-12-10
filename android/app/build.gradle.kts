import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. Locally: android/key.properties (never committed, see docs/RELEASE.md).
// In CI: the MOMO_* environment variables the workflows set from repository secrets.
// Without either, a release build stops: an APK signed with the debug key could be
// replaced by anyone, so it must never be distributed.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(property: String, environment: String): String? =
    (keyProperties.getProperty(property) ?: System.getenv(environment))?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("storeFile", "MOMO_KEYSTORE_PATH")

val buildsRelease = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
if (buildsRelease && releaseStoreFile == null) {
    throw GradleException(
        "Release builds need the release keystore: create android/key.properties " +
            "or set the MOMO_* variables (see docs/RELEASE.md).",
    )
}

android {
    namespace = "dev.momo.momo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Its own ID, so Momo Lite installs beside Momo. Use a domain you own before publishing.
        applicationId = "dev.momo.lite"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                // Relative paths in key.properties are relative to the android/ folder.
                storeFile = rootProject.file(releaseStoreFile)
                storePassword = signingValue("storePassword", "MOMO_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "MOMO_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "MOMO_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            // R8: shrinks and obfuscates the Kotlin/Java side and drops unused resources.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
