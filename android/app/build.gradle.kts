import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

// Ikon launcher = logo Yayasan Darul Fiqhi Abadi (v1.5.1, perbaikan pindah
// repo). File PNG biner tidak bisa ikut snapshot teks ke GitHub, jadi logo
// disimpan base64 teks di android/yayasan_logo.b64 (sudah ada di repo) dan
// di-decode di sini saat konfigurasi Gradle, sebelum resource diproses:
// menimpa ic_launcher.png bawaan Flutter di tiap mipmap dan menghapus ikon
// adaptif vector lama supaya launcher memakai logo yayasan di semua API.
// Ini menggantikan langkah decode di workflow repo lama yang hilang saat
// pindah ke mrodliarif-cloud/DaFin (penyebab logo berubah di v1.5.0).
val yayasanLogoB64 = rootProject.file("yayasan_logo.b64")
if (yayasanLogoB64.exists()) {
    val logoBytes = Base64.getDecoder()
        .decode(yayasanLogoB64.readText().replace(Regex("\\s"), ""))
    val resDir = file("src/main/res")
    for (density in listOf("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi")) {
        val dir = File(resDir, "mipmap-$density")
        dir.mkdirs()
        File(dir, "ic_launcher.png").writeBytes(logoBytes)
        File(dir, "ic_launcher_round.png").writeBytes(logoBytes)
    }
    File(resDir, "mipmap-anydpi-v26").deleteRecursively()
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci TETAP eksplisit (v1.0.5): baca android/key.properties bila ada.
// Latar: cara lama (decode keystore ke ~/.android/debug.keystore lalu berharap
// AGP memakainya) TERBUKTI gagal di log run #52 — sidik jari keystore di runner
// 42:D9:F0:55:...:E7, tapi sidik jari APK hasil build 60aaede2:... (kunci debug
// baru yang dibuat AGP sendiri di tiap runner). Karena itu release memakai
// signing config EKSPLISIT dari key.properties. Bila key.properties tidak ada
// (mis. build lokal), fallback ke signingConfigs debug supaya build tetap jalan.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "id.takterbatas.yayasanfinance"
    compileSdk = 36
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Core library desugaring (perbaikan Build APK run #117):
        // flutter_local_notifications memakai API Java 8+ (java.time).
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("fixed") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    defaultConfig {
        applicationId = "id.takterbatas.yayasanfinance"
        minSdk = 21
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Kunci tetap eksplisit bila key.properties ada; bila tidak ada,
            // pakai debug seperti semula (build tidak pernah gagal karena signing).
            // KONSEKUENSI JUJUR: APK ini memakai kunci debug tetap (bukan kunci
            // release). v1.0.5 tetap TIDAK bisa menimpa v1.0.3 yang terpasang,
            // karena v1.0.3 ditandatangani kunci acak yang sudah hilang — butuh
            // satu kali uninstall terakhir, baru setelah itu update bisa menimpa.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("fixed")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    // Core library desugaring (perbaikan Build APK run #117/#118).
    // Versi 2.1.5 dipakai karena flutter_local_notifications menuntut
    // desugar_jdk_libs >= 2.1.4 (run #118 gagal dengan 2.0.4).
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

flutter {
    source = "../.."
}
