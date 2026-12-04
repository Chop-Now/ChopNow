import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { stream ->
        keystoreProperties.load(stream)
    }
}

// Anything built in release mode (an App Bundle for Play, or an APK that may be
// handed to someone) must be signed with the real upload key. Without this guard
// a missing or half-filled key.properties silently falls back to the debug key
// below, and the result is either rejected by Play only after you have uploaded
// it, or - worse - an APK signed with a publicly known debug key goes out.
// To deliberately build a release APK for your own device without the real key,
// pass -PallowDebugSigning=true (or set ALLOW_DEBUG_SIGNING=true).
val allowDebugSigning = (project.findProperty("allowDebugSigning") as String?) == "true" ||
    System.getenv("ALLOW_DEBUG_SIGNING") == "true"
val buildsRelease = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true) &&
        (it.contains("bundle", ignoreCase = true) || it.contains("assemble", ignoreCase = true))
}
val buildsPlayBundle = buildsRelease && !allowDebugSigning
if (buildsPlayBundle) {
    if (!keystorePropertiesFile.exists()) {
        throw GradleException(
            "A release build needs android/key.properties (see android/key.properties.example " +
                "and the 'Release signing' section of Mobile/README.md). Refusing to sign with the debug key. " +
                "For a throwaway local build only, pass -PallowDebugSigning=true."
        )
    }
    val missing = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .filter { keystoreProperties.getProperty(it).isNullOrBlank() }
    if (missing.isNotEmpty()) {
        throw GradleException("android/key.properties is missing: ${missing.joinToString(", ")}")
    }
    val storePath = keystoreProperties.getProperty("storeFile")
    if (!file(storePath).exists()) {
        throw GradleException(
            "android/key.properties storeFile points to '$storePath', which doesn't exist " +
                "(relative paths are resolved from android/app/)."
        )
    }
}

android {
    namespace = "com.chopnow.chopnow"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { path -> file(path) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    defaultConfig {
        applicationId = "com.chopnow.chopnow"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}
