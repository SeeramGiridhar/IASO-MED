import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Apply Firebase Google Services only when google-services.json is present (local or decoded in CI).
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

val releaseKeystoreFile = file("release.keystore")
val hasReleaseKeystore = releaseKeystoreFile.exists()

// Detect `--dart-define=PLAY_STORE_BUILD=true` (Base64 comma-separated tokens from Flutter Gradle plugin).
val dartDefinesRaw = project.findProperty("dart-defines")?.toString().orEmpty()
val isPlayStoreBuild = dartDefinesRaw
    .split(",")
    .mapNotNull { token ->
        val trimmed = token.trim()
        if (trimmed.isEmpty()) return@mapNotNull null
        runCatching {
            String(Base64.getDecoder().decode(trimmed), Charsets.UTF_8).trim()
        }.getOrNull()
    }
    .any { it == "PLAY_STORE_BUILD=true" } || System.getenv("PLAY_STORE_BUILD") == "true"

android {
    namespace = "com.iasomed.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications for Java 8+ time APIs.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Locked forever so all future APK releases upgrade cleanly in-place.
        applicationId = "com.iasomed.mobile"
        // Minimum API 24 required by image_picker, local_auth, url_launcher & lifecycle plugins.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = releaseKeystoreFile
                storePassword = System.getenv("KEYSTORE_PASSWORD") ?: "android"
                keyAlias = System.getenv("KEY_ALIAS") ?: "androiddebugkey"
                keyPassword = System.getenv("KEY_PASSWORD") ?: "android"
            }
        }
    }

    lint {
        // Avoid third-party plugin lintVital crashes; our own code is checked by `flutter analyze` + `flutter test`.
        checkReleaseBuilds = false
        abortOnError = false
    }

    packaging {
        jniLibs {
            // Keep native libraries uncompressed for 16 KB Android 15+ page-size alignment.
            useLegacyPackaging = false
        }
    }

    buildTypes {
        release {
            // CI verifies release.keystore exists and checks the resulting APK/AAB SHA-256 cert.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    if (isPlayStoreBuild) {
        sourceSets.getByName("release") {
            manifest.srcFile("src/playstore/AndroidManifest.xml")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
