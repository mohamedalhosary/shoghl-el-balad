#!/usr/bin/env python3
"""يربط Firebase بمشروع أندرويد اللي بيتولّد في الـCI (flutter create بيعمل scaffold جديد
في كل بناء، فأي تعديل على Gradle أو المانيفست لازم يتعمل هنا مش في الريبو).

بيعمل ٣ حاجات:
1) يسجّل بلجن com.google.gms.google-services ويطبّقه على :app
2) يضيف deep link للرجوع من جوجل (com.shoghlelbalad.app://login-callback)
3) يضيف إذن الإشعارات POST_NOTIFICATIONS
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "app"
PLUGIN_VER = "4.4.2"
SCHEME = "com.shoghlelbalad.app"
HOST = "login-callback"


def patch_gradle() -> None:
    kts_settings = ROOT / "android/settings.gradle.kts"
    if kts_settings.exists():
        s = kts_settings.read_text(encoding="utf-8")
        if "google-services" not in s:
            s = s.replace(
                "plugins {",
                'plugins {\n    id("com.google.gms.google-services") version "%s" apply false' % PLUGIN_VER,
                1,
            )
            kts_settings.write_text(s, encoding="utf-8")
        app_gradle = ROOT / "android/app/build.gradle.kts"
        s = app_gradle.read_text(encoding="utf-8")
        if "google-services" not in s:
            s += '\napply(plugin = "com.google.gms.google-services")\n'
            app_gradle.write_text(s, encoding="utf-8")
        print("gradle: kotlin dsl patched")
        return

    groovy_settings = ROOT / "android/settings.gradle"
    s = groovy_settings.read_text(encoding="utf-8")
    if "google-services" not in s:
        s = s.replace(
            "plugins {",
            "plugins {\n    id 'com.google.gms.google-services' version '%s' apply false" % PLUGIN_VER,
            1,
        )
        groovy_settings.write_text(s, encoding="utf-8")
    app_gradle = ROOT / "android/app/build.gradle"
    s = app_gradle.read_text(encoding="utf-8")
    if "google-services" not in s:
        s += "\napply plugin: 'com.google.gms.google-services'\n"
        app_gradle.write_text(s, encoding="utf-8")
    print("gradle: groovy dsl patched")


def patch_manifest() -> None:
    mf = ROOT / "android/app/src/main/AndroidManifest.xml"
    s = mf.read_text(encoding="utf-8")
    if "POST_NOTIFICATIONS" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application',
            1,
        )
    # قناة الإشعارات الافتراضية: لازم تطابق اللي التطبيق بينشئه في push.dart
    # (shoghl_notifications) عشان الإشعار يطلع بالشكل والـimportance الصح.
    if "default_notification_channel_id" not in s:
        meta = (
            '        <meta-data\n'
            '            android:name="com.google.firebase.messaging.default_notification_channel_id"\n'
            '            android:value="shoghl_notifications" />\n'
        )
        if "</application>" in s:
            s = s.replace("</application>", meta + "    </application>", 1)
        else:
            print("manifest: no </application> tag found", file=sys.stderr)
            sys.exit(1)
    if HOST not in s:
        intent = (
            "            <intent-filter>\n"
            '                <action android:name="android.intent.action.VIEW" />\n'
            '                <category android:name="android.intent.category.DEFAULT" />\n'
            '                <category android:name="android.intent.category.BROWSABLE" />\n'
            '                <data android:scheme="%s" android:host="%s" />\n'
            "            </intent-filter>\n" % (SCHEME, HOST)
        )
        if "</activity>" in s:
            s = s.replace("</activity>", intent + "        </activity>", 1)
        else:
            print("manifest: no </activity> tag found", file=sys.stderr)
            sys.exit(1)
    # النسخ الاحتياطي مقفول: بيانات التطبيق فيها توكن الجلسة، ومش عايزينها تتنسخ
    # على Google Drive ولا تترجّع على جهاز تاني.
    if "android:allowBackup" not in s:
        s = s.replace(
            "<application",
            '<application\n        android:allowBackup="false"\n        android:fullBackupContent="false"',
            1,
        )
    import re as _re
    s = _re.sub(r'android:label="[^"]*"', 'android:label="شغل البلد"', s, count=1)
    mf.write_text(s, encoding="utf-8")
    print("manifest: deep link + notifications permission in place")
    print("manifest: app label = شغل البلد")
    print("manifest: allowBackup = false")


def patch_signing() -> None:
    """لو الـCI باعت keystore في الأسرار، نوقّع بيه بدل debug key."""
    import base64
    import os

    b64 = os.environ.get("KEYSTORE_BASE64", "").strip()
    if not b64:
        print("signing: مفيش KEYSTORE_BASE64 — البناء هيتوقّع بـdebug")
        return
    store = ROOT / "android/app/shoghl-release.jks"
    store.write_bytes(base64.b64decode(b64))
    store_pass = os.environ["KEYSTORE_PASSWORD"]
    alias = os.environ.get("KEY_ALIAS", "shoghl")
    key_pass = os.environ.get("KEY_PASSWORD", store_pass)

    kts = ROOT / "android/app/build.gradle.kts"
    if kts.exists():
        s = kts.read_text(encoding="utf-8")
        if "shoghlRelease" not in s:
            s = s.replace(
                "android {",
                'android {\n    signingConfigs {\n        create("shoghlRelease") {\n'
                '            storeFile = file("shoghl-release.jks")\n'
                '            storePassword = System.getenv("KEYSTORE_PASSWORD")\n'
                '            keyAlias = System.getenv("KEY_ALIAS")\n'
                '            keyPassword = System.getenv("KEY_PASSWORD")\n'
                '            enableV1Signing = true\n'
                '            enableV2Signing = true\n'
                '            enableV3Signing = true\n'
                "        }\n    }\n",
                1,
            )
            if "buildTypes" in s:
                s = s.replace(
                    "buildTypes {",
                    'buildTypes {\n        getByName("release") { signingConfig = signingConfigs.getByName("shoghlRelease") }',
                    1,
                )
            else:
                s += '\nandroid { buildTypes { getByName("release") { signingConfig = signingConfigs.getByName("shoghlRelease") } } }\n'
            # بلوك release الأصلي بيحدد signingConfig = debug، وده بيغلب
            # أي إعداد قبله في نفس البلوك — فنستبدله هو نفسه.
            s = s.replace(
                'signingConfig = signingConfigs.getByName("debug")',
                'signingConfig = signingConfigs.getByName("shoghlRelease")',
            )
            kts.write_text(s, encoding="utf-8")
        print("signing: kotlin dsl patched")
        return

    gr = ROOT / "android/app/build.gradle"
    s = gr.read_text(encoding="utf-8")
    if "shoghlRelease" not in s:
        s = s.replace(
            "android {",
            'android {\n    signingConfigs {\n        shoghlRelease {\n'
            '            storeFile file("shoghl-release.jks")\n'
            "            storePassword System.getenv('KEYSTORE_PASSWORD')\n"
            "            keyAlias System.getenv('KEY_ALIAS')\n"
            "            keyPassword System.getenv('KEY_PASSWORD')\n"
            "            enableV1Signing true\n"
            "            enableV2Signing true\n"
            "            enableV3Signing true\n"
            "        }\n    }\n",
            1,
        )
        s = s.replace(
            "buildTypes {",
            "buildTypes {\n        release { signingConfig signingConfigs.shoghlRelease }",
            1,
        )
        gr.write_text(s, encoding="utf-8")
    print("signing: groovy dsl patched")


def enable_r8() -> None:
    """R8 في نسخة release: تصغير وتقليم الموارد مع قواعد proguard."""
    kts = ROOT / "android/app/build.gradle.kts"
    if kts.exists():
        s = kts.read_text(encoding="utf-8")
        if "isMinifyEnabled" not in s:
            s += (
                "\nandroid {\n    buildTypes {\n        getByName(\"release\") {\n"
                "            isMinifyEnabled = true\n            isShrinkResources = true\n"
                "            proguardFiles(getDefaultProguardFile(\"proguard-android-optimize.txt\"), \"proguard-rules.pro\")\n"
                "        }\n    }\n}\n"
            )
            kts.write_text(s, encoding="utf-8")
        print("minify: enabled (kts)")
        return
    gr = ROOT / "android/app/build.gradle"
    s = gr.read_text(encoding="utf-8")
    if "minifyEnabled" not in s:
        s = s.replace(
            "buildTypes {",
            "buildTypes {\n        release {\n            minifyEnabled true\n            shrinkResources true\n"
            "            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'\n        }",
            1,
        )
        gr.write_text(s, encoding="utf-8")
    print("minify: enabled (groovy)")


PROGUARD_RULES = """# شغل البلد — قواعد R8
# فلاتر
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.** { *; }
# Firebase / FCM / Crashlytics
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.firebase.crashlytics.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
# Play Core مش موجود في التطبيق (مفيش deferred components) — فلاتر بيشاور عليه في الكود بس
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
# أخطاء مقروءة في Crashlytics
-keepattributes SourceFile,LineNumberTable,Signature,*Annotation*,EnclosingMethod,InnerClasses
-renamesourcefileattribute SourceFile
"""


def write_proguard_rules() -> None:
    """قواعد R8 بتتكتب جوه مجلد التطبيق قبل البناء."""
    f = ROOT / "android/app/proguard-rules.pro"
    f.write_text(PROGUARD_RULES, encoding="utf-8")
    print("proguard-rules.pro written")


def install_icon() -> None:
    """أيقونة التطبيق تبقى شغل البلد بدل أيقونة فلاتر الافتراضية."""
    import shutil

    src = ROOT / "assets/branding"
    mapping = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    res = ROOT / "android/app/src/main/res"
    done = 0
    for dens, size in mapping.items():
        f = src / ("icon-%d.png" % size)
        d = res / ("mipmap-" + dens)
        if f.exists() and d.exists():
            shutil.copyfile(f, d / "ic_launcher.png")
            done += 1
    print("icon: %d densities replaced" % done)



def install_splash() -> None:
    """سبلاش أصلي كحلي بلوجو شغل البلد — بدل شاشة فلاتر البيضا/السودا."""
    import shutil

    res = ROOT / "android/app/src/main/res"
    values = res / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "colors.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <color name="splash_bg">#1B2440</color>\n'
        "</resources>\n",
        encoding="utf-8",
    )

    logo_src = ROOT / "assets/branding/icon-512.png"
    drawable = res / "drawable"
    drawable.mkdir(parents=True, exist_ok=True)
    if logo_src.exists():
        shutil.copyfile(logo_src, drawable / "splash_logo.png")

    (drawable / "launch_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <item android:drawable="@color/splash_bg" />\n'
        "    <item>\n"
        '        <bitmap android:gravity="center" android:src="@drawable/splash_logo" />\n'
        "    </item>\n"
        "</layer-list>\n",
        encoding="utf-8",
    )

    styles = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">\n'
        '        <item name="android:windowBackground">@drawable/launch_background</item>\n'
        "    </style>\n"
        '    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">\n'
        '        <item name="android:windowBackground">@color/splash_bg</item>\n'
        "    </style>\n"
        "</resources>\n"
    )
    for d in ("values", "values-night"):
        vd = res / d
        vd.mkdir(parents=True, exist_ok=True)
        (vd / "styles.xml").write_text(styles, encoding="utf-8")

    v31 = res / "values-v31"
    v31.mkdir(parents=True, exist_ok=True)
    (v31 / "styles.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        '    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">\n'
        '        <item name="android:windowSplashScreenBackground">@color/splash_bg</item>\n'
        '        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_logo</item>\n'
        '        <item name="android:windowBackground">@drawable/launch_background</item>\n'
        "    </style>\n"
        '    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">\n'
        '        <item name="android:windowBackground">@color/splash_bg</item>\n'
        "    </style>\n"
        "</resources>\n",
        encoding="utf-8",
    )
    print("splash: navy launch theme + logo in place")



def enable_desugaring() -> None:
    """flutter_local_notifications 18 بيحتاج core library desugaring
    (java.time على minSdk أقل من 26). من غيره البناء بيفشل بـ
    "requires core library desugaring".
    ملاحظة مهمة: بنعدّل بلوك compileOptions الموجود بدل ما نضيف بلوك android{}
    جديد، وبنستخدم JavaVersion.VERSION_17 عشان يطابق Kotlin. ممنوع نستخدم
    kotlinOptions — AGP 9 بيعتبرها deprecated وبتوقع سكربت الـbuild."""
    import re

    kts = ROOT / "android/app/build.gradle.kts"
    if kts.exists():
        s = kts.read_text(encoding="utf-8")
        if "coreLibraryDesugaring" not in s:
            s = s.replace("JavaVersion.VERSION_11", "JavaVersion.VERSION_17")
            if re.search(r"compileOptions\s*\{", s):
                s = re.sub(r"compileOptions\s*\{",
                           "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
                           s, count=1)
            else:
                s += ("\nandroid {\n    compileOptions {\n"
                      "        isCoreLibraryDesugaringEnabled = true\n"
                      "        sourceCompatibility = JavaVersion.VERSION_17\n"
                      "        targetCompatibility = JavaVersion.VERSION_17\n    }\n}\n")
            s += ('\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n')
            kts.write_text(s, encoding="utf-8")
        print("desugaring: enabled (kts, JVM 17)")
        return
    gr = ROOT / "android/app/build.gradle"
    s = gr.read_text(encoding="utf-8")
    if "coreLibraryDesugaring" not in s:
        s = s.replace("JavaVersion.VERSION_11", "JavaVersion.VERSION_17")
        if re.search(r"compileOptions\s*\{", s):
            s = re.sub(r"compileOptions\s*\{",
                       "compileOptions {\n        coreLibraryDesugaringEnabled true",
                       s, count=1)
        else:
            s += ("\nandroid {\n    compileOptions {\n"
                  "        coreLibraryDesugaringEnabled true\n"
                  "        sourceCompatibility JavaVersion.VERSION_17\n"
                  "        targetCompatibility JavaVersion.VERSION_17\n    }\n}\n")
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
        gr.write_text(s, encoding="utf-8")
    print("desugaring: enabled (groovy, JVM 17)")


def main() -> None:
    cfg = ROOT / "android/app/google-services.json"
    if not cfg.exists():
        print("google-services.json مفقود في app/android/app/", file=sys.stderr)
        sys.exit(1)
    patch_gradle()
    patch_manifest()
    patch_signing()
    enable_r8()
    enable_desugaring()
    write_proguard_rules()
    install_icon()
    install_splash()
    print("firebase wiring done")


if __name__ == "__main__":
    main()
