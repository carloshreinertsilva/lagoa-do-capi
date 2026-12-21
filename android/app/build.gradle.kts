import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase (estatísticas de uso). O google-services.json fica fora do
// repositório (docs/firebase.md): sem ele, o build segue sem o plugin e o jogo
// apenas não envia nada.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// ID do app no AdMob (único lugar no Android; no iOS fica em
// ios/Runner/Info.plist). App "CapiMatch!" do AdMob, criado em 21/12/2026. Em
// depuração os blocos continuam os de teste (lib/ads/ad_config.dart).
val admobAppId = "ca-app-pub-2477171262502738~7624632000"

// A chave de envio da Google Play fica fora do repositório: em
// android/key.properties (no computador) ou em variáveis de ambiente (no CI,
// vindas dos secrets do GitHub). Sem ela, o release usa a chave de debug, que
// serve para testar mas é recusada pela Play Store.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
fun signingValue(name: String, env: String): String? =
    keyProperties.getProperty(name) ?: System.getenv(env)
val uploadStoreFile = signingValue("storeFile", "CAPI_KEYSTORE_PATH")

android {
    namespace = "com.capimatch.app"
    // 37: o flutter_local_notifications (lembrete diário) exige; o alvo
    // (targetSdk) continua o do Flutter.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications (lembrete diário) usa java.time.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Nunca mude depois do primeiro envio à Google Play.
        applicationId = "com.capimatch.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        // 36 no Flutter 3.47.7.
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    signingConfigs {
        if (uploadStoreFile != null) {
            create("upload") {
                storeFile = rootProject.file(uploadStoreFile)
                storePassword = signingValue("storePassword", "CAPI_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "CAPI_KEY_ALIAS")
                keyPassword = signingValue("keyPassword", "CAPI_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (uploadStoreFile != null) {
                signingConfigs.getByName("upload")
            } else {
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
