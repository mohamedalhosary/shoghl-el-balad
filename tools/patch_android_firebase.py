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
    mf.write_text(s, encoding="utf-8")
    print("manifest: deep link + notifications permission in place")


def main() -> None:
    cfg = ROOT / "android/app/google-services.json"
    if not cfg.exists():
        print("google-services.json مفقود في app/android/app/", file=sys.stderr)
        sys.exit(1)
    patch_gradle()
    patch_manifest()
    print("firebase wiring done")


if __name__ == "__main__":
    main()
