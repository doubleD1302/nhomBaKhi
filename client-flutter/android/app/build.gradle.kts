import java.util.Base64
import java.net.URI

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val dartFlags = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").filter { it.isNotBlank() }.map { String(Base64.getDecoder().decode(it)) }
    .associate { it.substringBefore("=") to it.substringAfter("=", "") }
val demo = dartFlags["HAKI_DEMO"] == "true"
val cloudUsb = dartFlags["HAKI_CLOUD_USB"] == "true"
val online = dartFlags["HAKI_ONLINE"] == "true"
require(listOf(demo, cloudUsb, online).count { it } <= 1)
val edition = dartFlags["HAKI_EDITION"] ?: "all"
val keyPath = System.getenv("HAKI_KEY_FILE")
val signingPassword = System.getenv("HAKI_KEY_PASSWORD")
val keyName = System.getenv("HAKI_KEY_ALIAS") ?: "hakijob"
require(edition in listOf("all", "admin", "client") && (demo || edition == "all"))

android {
    namespace = "com.nhomxx.studentjobs"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    if (demo || cloudUsb) sourceSets.getByName("release").res.srcDir("src/demo/res")
    defaultConfig {
        applicationId = "com.nhombakhi.studentjobs"
        if (online) applicationIdSuffix = ".online"
        if (cloudUsb) applicationIdSuffix = ".cloudusb"
        if (demo) {
            applicationIdSuffix = if (edition == "all") ".demo" else ".demo." + edition
        }
        manifestPlaceholders["appLabel"] = when (edition) {
            "admin" -> "HakiJob Admin"
            "client" -> "HakiJob Client"
            else -> if (demo) "HakiJob Demo" else if (cloudUsb) "HakiJob Cloud USB" else if (online) "HakiJob Online" else "HakiJob"
        }
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("distribution") {
            if (!keyPath.isNullOrBlank()) storeFile = file(keyPath)
            storePassword = signingPassword
            keyAlias = keyName
            keyPassword = System.getenv("HAKI_ALIAS_PASSWORD") ?: signingPassword
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("distribution")
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        require(!keyPath.isNullOrBlank() && !signingPassword.isNullOrBlank()) {
            "Set HAKI_KEY_FILE and HAKI_KEY_PASSWORD. Debug signing is disabled."
        }
        if (!demo && !cloudUsb) {
            val api = URI(dartFlags["API_BASE_URL"].orEmpty())
            require(api.scheme == "https" && !api.host.isNullOrBlank() && api.path == "/api" &&
                api.userInfo == null && api.query == null && api.fragment == null &&
                api.host != "nhombakhi-backend.onrender.com") {
                "Set API_BASE_URL to the dedicated HTTPS production API ending in /api."
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation(project(":management"))
}

flutter {
    source = "../.."
}
