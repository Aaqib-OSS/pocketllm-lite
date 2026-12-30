import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Signed like Blorple's own releases: ANDROID_KEYSTORE_* variables, or
// Blorple's git-ignored android/key.properties. See docs/RELEASE_SIGNING.md.
val blorpleAndroid = rootProject.file("../../../android")
val keystoreProperties = Properties().apply {
    val file = File(blorpleAndroid, "key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(envName: String, propertyName: String): String? =
    System.getenv(envName)?.takeIf { it.isNotBlank() }
        ?: (keystoreProperties[propertyName] as String?)?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("ANDROID_KEYSTORE_PATH", "storeFile")

if (releaseStoreFile == null && project.findProperty("release.requireSigning") == "true") {
    throw GradleException("Release signing is required but no keystore was provided.")
}

android {
    namespace = "app.blorple.control"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "app.blorple.control"
        // Android 11: screenshots from an accessibility service.
        minSdk = 30
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Native code Blorple uses as well.
    sourceSets.getByName("main").kotlin.srcDir("../../../../packages/blorple_shared/kotlin")

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                // A relative path is relative to Blorple's own app module.
                storeFile = File(blorpleAndroid, "app").resolve(releaseStoreFile)
                storePassword = signingValue("ANDROID_KEYSTORE_PASSWORD", "storePassword")
                keyAlias = signingValue("ANDROID_KEY_ALIAS", "keyAlias")
                keyPassword = signingValue("ANDROID_KEY_PASSWORD", "keyPassword")
            }
        }
    }

    // Compressed libraries keep the download small.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(
                if (releaseStoreFile != null) "release" else "debug",
            )
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

flutter {
    source = "../.."
}

// The icon font comes in six more weights that this app never uses, 1.5 MB.
tasks.withType<Copy>().matching { it.name.startsWith("copyFlutterAssets") }.configureEach {
    exclude("**/LucideVariable-w*.ttf")
}

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.7.3")
    // Has Android compile src/main/baseline-prof.txt when the app is installed.
    implementation("androidx.profileinstaller:profileinstaller:1.4.1")
    testImplementation("junit:junit:4.13.2")
}
