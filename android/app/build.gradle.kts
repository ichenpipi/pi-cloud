import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

/**
 * 读取签名配置项：优先读取本机 `android/key.properties`，其次回退至环境变量与默认值
 */
fun resolveSigningProperty(propKey: String, envKey: String, fallback: String = ""): String {
    val fromFile = keystoreProperties.getProperty(propKey)?.trim().orEmpty()
    if (fromFile.isNotEmpty()) {
        return fromFile
    }

    val fromEnv = System.getenv(envKey)?.trim().orEmpty()
    if (fromEnv.isNotEmpty()) {
        return fromEnv
    }

    return fallback
}

val releaseStoreFilePath = resolveSigningProperty(
    propKey = "storeFile",
    envKey = "PICLOUD_KEYSTORE_FILE",
    fallback = "app/pi-cloud-release.jks",
)
val releaseStoreFile: File = if (File(releaseStoreFilePath).isAbsolute) {
    File(releaseStoreFilePath)
} else {
    rootProject.file(releaseStoreFilePath)
}
val releaseKeyAlias = resolveSigningProperty(
    propKey = "keyAlias",
    envKey = "PICLOUD_KEY_ALIAS",
    fallback = "picloud",
)
val releaseStorePassword = resolveSigningProperty(
    propKey = "storePassword",
    envKey = "PICLOUD_STORE_PASSWORD",
)
val releaseKeyPassword = resolveSigningProperty(
    propKey = "keyPassword",
    envKey = "PICLOUD_KEY_PASSWORD",
    fallback = releaseStorePassword,
)
val hasReleaseSigning =
    releaseStoreFile.exists() &&
        releaseStorePassword.isNotEmpty() &&
        releaseKeyPassword.isNotEmpty()

android {
    namespace = "com.ichenpipi.picloud"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.ichenpipi.picloud"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                logger.lifecycle(
                    "[gradle][signing] Release keystore credentials not configured; falling back to debug signing."
                )
                signingConfigs.getByName("debug")
            }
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
