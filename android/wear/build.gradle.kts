import java.io.FileInputStream
import java.util.Properties

// U5-B: PackBuddy for Wear OS. Shows the next trip's countdown, packing share and ticket notes
// that the phone app sends over the Data Layer (text only). Not a Flutter module.
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

// The Data Layer only pairs apps with the same package name AND signing key, so release uses the
// phone's upload key from android/key.properties (storeFile relative to android/app, like :app).
// Without it the release APK stays unsigned; :app already stops release builds in that case.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}
val hasReleaseSigning = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !keystoreProperties.getProperty(it).isNullOrBlank() }

// Same version name as pubspec.yaml; the code is offset so it never collides with phone APKs.
val pubspecVersion = Regex("""(?m)^version:\s*([^+\s]+)\+(\d+)""")
    .find(rootProject.file("../pubspec.yaml").readText())
val wearVersionName = pubspecVersion?.groupValues?.get(1) ?: "1.0.0"
val wearVersionCode = 300_000_000 + (pubspecVersion?.groupValues?.get(2)?.toInt() ?: 1)

android {
    namespace = "com.sleepyhead.packbuddy.wear"
    compileSdk = 37

    defaultConfig {
        applicationId = "com.sleepyhead.packbuddy"
        minSdk = 30
        targetSdk = 36
        versionCode = wearVersionCode
        versionName = wearVersionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = rootProject.file("app").resolve(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) signingConfigs.getByName("release") else null
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("androidx.activity:activity-compose:1.13.0")
    implementation("androidx.wear.compose:compose-material3:1.7.2")
    implementation("androidx.wear.compose:compose-foundation:1.7.2")
    implementation("androidx.wear.tiles:tiles:1.6.2")
    implementation("androidx.wear.protolayout:protolayout:1.4.2")
    implementation("androidx.wear.protolayout:protolayout-material3:1.4.2")
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
}
