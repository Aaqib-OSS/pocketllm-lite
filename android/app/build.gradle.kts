import java.util.Base64
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The Google Play build needs both flags: `--dart-define=STORE=play` for the
// Dart side and `--android-project-arg=store=play` for the manifest and the
// native installer. One without the other would ship half an updater to Play.
val isPlayBuild = project.findProperty("store") == "play"
val dartStoreIsPlay = (project.findProperty("dart-defines") as String?)
    .orEmpty()
    .split(",")
    .filter { it.isNotBlank() }
    .any { String(Base64.getDecoder().decode(it)) == "STORE=play" }
if (gradle.startParameter.taskNames.any { it.contains("Release") } &&
    isPlayBuild != dartStoreIsPlay
) {
    throw GradleException(
        "A Google Play build needs both --dart-define=STORE=play and " +
            "--android-project-arg=store=play."
    )
}

// Release signing inputs, in priority order:
//   1. Environment variables (CI): ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD,
//      ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD
//   2. android/key.properties (local maintainer builds; git-ignored)
// Neither is ever committed. See docs/RELEASE_SIGNING.md.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

fun signingValue(envName: String, propertyName: String): String? =
    System.getenv(envName)?.takeIf { it.isNotBlank() }
        ?: (keystoreProperties[propertyName] as String?)?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("ANDROID_KEYSTORE_PATH", "storeFile")
val releaseStorePassword = signingValue("ANDROID_KEYSTORE_PASSWORD", "storePassword")
val releaseKeyAlias = signingValue("ANDROID_KEY_ALIAS", "keyAlias")
val releaseKeyPassword = signingValue("ANDROID_KEY_PASSWORD", "keyPassword")
val hasReleaseSigning = listOf(
    releaseStoreFile, releaseStorePassword, releaseKeyAlias, releaseKeyPassword
).all { it != null }

// Official release builds pass -Prelease.requireSigning=true. They must fail
// loudly instead of quietly producing a debug-signed APK.
val requireReleaseSigning =
    (project.findProperty("release.requireSigning") as String?) == "true"
if (requireReleaseSigning && !hasReleaseSigning) {
    throw GradleException(
        "Release signing is required but no keystore was provided. Set the " +
            "ANDROID_KEYSTORE_* environment variables or create android/key.properties. " +
            "Refusing to fall back to the debug key."
    )
}

android {
    namespace = "com.pocketllm.pocketllm_lite"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_1_8.toString()
    }

    defaultConfig {
        applicationId = "app.blorple.android"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Keep versionCode above the 4xxx builds some local APKs were made
        // with (v1.0.58 -> 4058). A plain patch number (58) is treated as a
        // downgrade by Android and makes `flutter run` uninstall the app,
        // deleting local chats and models. The offset grows with the patch,
        // so versionCode stays monotonic for every future release.
        versionCode = flutter.versionCode + 4000
        versionName = flutter.versionName
        // Play does not allow an app to install its own updates. With this
        // false the APK installer is never wired up and R8 removes it.
        buildConfigField(
            "boolean",
            "SELF_UPDATE",
            (!isPlayBuild).toString(),
        )
    }

    buildFeatures {
        buildConfig = true
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
            }
        }
    }

    // Native code the phone control app uses as well.
    sourceSets.getByName("main").kotlin.srcDir("../../packages/blorple_shared/kotlin")

    // Google Play build: `flutter build appbundle --release
    // --dart-define=STORE=play --android-project-arg=store=play`. Removes the
    // self-update install permission and its file provider, which Play does
    // not allow.
    if (isPlayBuild) {
        sourceSets.getByName("release").manifest.srcFile("src/play/AndroidManifest.xml")
        // Image Studio makes no pictures in this build
        // (BuildConfig.imageStudioAvailable).
        packaging {
            jniLibs {
                excludes += "**/libstable-diffusion.so"
            }
        }
    } else {
        // Store native libraries compressed in non-Play APKs (arm64 APK ~201 MB
        // -> ~85 MB download). Play builds stay unchanged because Play
        // compresses App Bundle downloads itself.
        packaging {
            jniLibs {
                useLegacyPackaging = true
            }
        }
    }

    buildTypes {
        debug {
            buildConfigField("boolean", "ENFORCE_SIGNATURE", "false")
        }
        getByName("profile") {
            buildConfigField("boolean", "ENFORCE_SIGNATURE", "false")
        }
        release {
            // Signing config - using release keystore if available, fallback to debug for development
            // Without a release keystore (and without -Prelease.requireSigning)
            // local builds use the debug key. Such APKs are engineering
            // builds only and cannot be upgraded to a properly signed build.
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            
            // Enable ProGuard/R8 for shrinking, optimization, and obfuscation
            isMinifyEnabled = true
            isShrinkResources = true

            // Official builds refuse to run once re-signed (SignatureGuard).
            buildConfigField("boolean", "ENFORCE_SIGNATURE", requireReleaseSigning.toString())
            
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

// Debug and profile builds sit above every release versionCode, including
// split-per-abi APKs (arm64 is 2000 higher, x86_64 4000 higher). Otherwise
// `flutter run` over a split release hits INSTALL_FAILED_VERSION_DOWNGRADE,
// and flutter's fallback is to uninstall the app, deleting chats and models.
androidComponents {
    onVariants { variant ->
        if (variant.buildType != "release") {
            variant.outputs.forEach { it.versionCode.set(flutter.versionCode + 8000) }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("androidx.activity:activity-ktx:1.10.1")
    implementation("com.google.mlkit:text-recognition:16.0.1")
    implementation("com.google.mlkit:translate:17.0.3")
    implementation("com.google.mlkit:language-id:17.0.6")
    implementation("com.google.android.gms:play-services-mlkit-subject-segmentation:16.0.0-beta1")
    // Downloads that survive the app being closed or killed (ModelDownloadWorker).
    implementation("androidx.work:work-runtime-ktx:2.9.1")
    implementation("com.google.guava:guava:33.0.0-android")
    // Runs a script before a page preview's own (PreviewLockHandler).
    implementation("androidx.webkit:webkit:1.15.0")
}
