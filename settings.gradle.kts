pluginManagement {
    val flutterModuleDir = file("platforms/android-settings-flutter")
    val flutterLocalProperties = flutterModuleDir.resolve(".android/local.properties")
    val flutterSdkPath = run {
        val properties = java.util.Properties()
        if (flutterLocalProperties.exists()) {
            flutterLocalProperties.inputStream().use { properties.load(it) }
        }
        properties.getProperty("flutter.sdk")
            ?: System.getenv("FLUTTER_ROOT")
            ?: error(
                "Flutter SDK not found. Run `flutter pub get` in platforms/android-settings-flutter " +
                    "(or set FLUTTER_ROOT) before invoking Gradle."
            )
    }
    settings.extensions.extraProperties.set("flutterSdkPath", flutterSdkPath)
    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")
    repositories {
        gradlePluginPortal()
        mavenCentral()
        google {
            content {
                includeGroupByRegex("com\\.android.*")
                includeGroupByRegex("com\\.google.*")
                includeGroupByRegex("androidx.*")
            }
        }
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.PREFER_SETTINGS)
    repositories {
        google()
        mavenCentral()
        maven("https://jitpack.io") {
            content { includeGroup("cz.adaptech.tesseract4android") }
        }
        maven("https://storage.googleapis.com/download.flutter.io")
    }
}

rootProject.name = "ZIME"
include(":app")
include(":plugin-core")
include(":flutter")
project(":flutter").projectDir = file("platforms/android-settings-flutter/.android/Flutter")
