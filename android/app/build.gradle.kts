import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystorePropertiesFile = rootProject.file("key.properties")
require(keystorePropertiesFile.isFile) {
    "File android/key.properties mancante. Configurare la firma Ainapp."
}

val keystoreProperties = Properties().apply {
    keystorePropertiesFile.inputStream().use { load(it) }
}

fun signingProperty(name: String): String =
    keystoreProperties.getProperty(name)?.takeIf { it.isNotEmpty() }
        ?: error("Proprieta di firma mancante: $name")

android {
    namespace = "com.oneapp.one_app"
    compileSdk = 36
    ndkVersion = "30.0.16248370"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.oneapp.one_app"
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = 36
        versionCode = flutter.versionCode
        // Versione pubblica Ainapp a quattro componenti.
        versionName = "26.12.31.03"
    }

    signingConfigs {
        create("release") {
            keyAlias = signingProperty("keyAlias")
            keyPassword = signingProperty("keyPassword")
            storeFile = file(signingProperty("storeFile"))
            storePassword = signingProperty("storePassword")
        }
    }

    // APK compatti: le librerie native vengono compresse nell'APK
    // ed estratte da Android durante l'installazione.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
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

dependencies {
    implementation("net.java.dev.jna:jna:5.18.1@aar")
    implementation("com.alphacephei:vosk-android:0.3.75@aar")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
