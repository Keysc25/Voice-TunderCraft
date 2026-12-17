import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// A missing keystore fails the release build on purpose; there is no debug-key fallback.
val signingDir = rootProject.file("../../voice-tundercraft-signing")
val signingProps = Properties().apply {
    val file = File(signingDir, "key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "com.svg.svg_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "store.tundercraft.voice"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // --split-per-abi sudah memilih arsitekturnya sendiri.
        if (!project.hasProperty("split-per-abi")) {
            ndk {
                // Flutter's defaults also admit plugin libraries for other architectures.
                abiFilters.clear()
                abiFilters.add("arm64-v8a")
                abiFilters.add("armeabi-v7a")
            }
        }
    }

    signingConfigs {
        create("release") {
            storeFile = File(signingDir, signingProps.getProperty("storeFile", "tundercraft-voice.jks"))
            storePassword = signingProps.getProperty("storePassword")
            keyAlias = signingProps.getProperty("keyAlias")
            keyPassword = signingProps.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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
