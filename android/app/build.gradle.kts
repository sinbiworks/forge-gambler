import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ── 출시용 서명 키(업로드 키) 읽기 ─────────────────────────────────────────────
// 구글 플레이에 올리는 파일은 '업로드 키'로 서명해야 한다. 키 파일과 비밀번호는 절대
// 레포에 올리지 않는다(.gitignore가 *.jks, *.keystore, key.properties를 막는다).
// 키 정보는 아래 두 곳 중 한 곳에서 읽는다.
//   1) 내 컴퓨터: android/key.properties 파일 (storeFile, storePassword, keyAlias, keyPassword)
//   2) GitHub Actions: 환경 변수 ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD,
//      ANDROID_KEY_ALIAS, ANDROID_KEY_PASSWORD (GitHub Secrets에서 넣어 준다)
// 둘 다 없으면 지금처럼 디버그 키로 서명한다. 폰에 직접 설치하는 테스트 APK는 되지만,
// 구글 플레이에는 올릴 수 없다. 자세한 방법은 docs/RELEASE.md.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

/// key.properties 값이 있으면 그것을, 없으면 환경 변수를 쓴다.
fun signingValue(propertyName: String, envName: String): String? =
    keyProperties.getProperty(propertyName)?.takeIf { it.isNotBlank() }
        ?: System.getenv(envName)?.takeIf { it.isNotBlank() }

val uploadStoreFile = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")
val uploadStorePassword = signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
val uploadKeyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
val uploadKeyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")

// 네 값이 모두 있고 키 파일이 실제로 있을 때만 업로드 키로 서명한다.
val hasUploadKey = listOf(uploadStoreFile, uploadStorePassword, uploadKeyAlias, uploadKeyPassword)
    .all { it != null } && file(uploadStoreFile!!).exists()

android {
    namespace = "com.sinbiworks.forge_gambler"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // 구글 플레이에서 앱을 구분하는 이름. 한 번 올리면 바꿀 수 없다.
        applicationId = "com.sinbiworks.forge_gambler"
        // 최소 안드로이드 7.0(API 24), 목표 API 36(Flutter 기본값). 구글 플레이 요구(35 이상)를 넘는다.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // 버전 번호는 pubspec.yaml의 version(1.0.0+빌드번호)에서 온다.
        // GitHub Actions는 --build-number로 실행 번호를 넣어서, 올릴 때마다 번호가 커진다
        // (구글 플레이는 같은 번호나 더 작은 번호를 다시 받지 않는다).
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                storeFile = file(uploadStoreFile!!)
                storePassword = uploadStorePassword
                keyAlias = uploadKeyAlias
                keyPassword = uploadKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // R8이 지우면 안 되는 클래스 목록(켜자마자 꺼지는 문제 방지). 파일 안 설명 참고.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
            if (hasUploadKey) {
                signingConfig = signingConfigs.getByName("upload")
            } else {
                // 업로드 키가 없으면 디버그 키로 서명한다(폰 설치용 테스트 APK만 가능).
                logger.warn("[대장간 도박사] 업로드 키가 없어 디버그 키로 서명합니다. 구글 플레이에는 올릴 수 없어요. docs/RELEASE.md 참고")
                signingConfig = signingConfigs.getByName("debug")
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
