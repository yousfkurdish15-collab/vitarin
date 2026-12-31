#!/usr/bin/env bash
# دروستکردنی ئەپی ئەندرۆید لە سەرچاوەکە (lib + assets + pubspec.yaml).
# ئەنجام: app/build/app/outputs/flutter-apk/app-release.apk
# بۆ Play Store: لەبری apk، «flutter build appbundle» بەکاربهێنە و بە کلیلی خۆت واژووی بکە (بڕوانە GUIDE-KU.md).
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf app
flutter create --platforms=android --project-name vitarin --org app.vitarin app
rm -rf app/lib app/test
cp -r lib assets pubspec.yaml app/
python3 tools/make_options.py firebase-config.txt app/lib/firebase_options.dart
M=app/android/app/src/main/AndroidManifest.xml
# ناوی ئەپ و دەسەڵاتەکان: ئینتەرنێت، شوێن (GPS)، مایکرۆفۆن (دەنگ)، کامێرا
sed -i 's#android:label="vitarin"#android:label="Vitarin"#' "$M"
sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <uses-permission android:name="android.permission.CAMERA"/>\n    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application#' "$M"
# url_launcher: کردنەوەی لینک (دابەزاندنی وەشانی نوێ، Google Maps، تەلەفۆن)
sed -i 's#</manifest>#    <queries>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>\n        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>\n    </queries>\n</manifest>#' "$M"
# Firebase پێویستی بە ئەندرۆیدی ٦ (API 23) یان نوێترە
G=app/android/app/build.gradle.kts
if [ -f "$G" ]; then sed -i 's/minSdk = flutter.minSdkVersion/minSdk = maxOf(23, flutter.minSdkVersion)/' "$G"; fi
# lint ـی Android لەگەڵ firebase_core تێک دەچێت (هەڵەی ناو lint خۆی)، بۆیە دەیوەستێنین
cat >> app/android/build.gradle.kts <<'K'

gradle.taskGraph.whenReady {
    allTasks.filter { it.name.startsWith("lintVital") }.forEach { it.enabled = false }
}
K
# واژووی جێگیر (کلیلی تاقیکردنەوە، نهێنی نییە): وەشانی نوێ ڕاستەوخۆ دەچێتە سەر کۆنەکە بێ لابردن.
# بۆ Play Store کلیلێکی نهێنی و جیاواز بەکاربهێنە، هەرگیز ئەم کلیلە.
G=app/android/app/build.gradle.kts
python3 - "$G" <<'P'
import sys
p=sys.argv[1]; s=open(p).read()
s=s.replace('    buildTypes {', '''    signingConfigs {
        create("vitarinTest") {
            storeFile = file("../../../tools/android-key/vitarin-test.jks")
            storePassword = "vitarintest"
            keyAlias = "vitarintest"
            keyPassword = "vitarintest"
        }
    }

    buildTypes {''',1)
s=s.replace('signingConfig = signingConfigs.getByName("debug")','signingConfig = signingConfigs.getByName("vitarinTest")')
open(p,'w').write(s)
P
grep -q vitarinTest "$G"
# ئایکۆنی ئەپ و پەڕەی چاوەڕوانی بە لۆگۆی ڤیتارین (tools/android)
R=app/android/app/src/main/res
cp -r tools/android/. "$R"/
for f in "$R/drawable/launch_background.xml" "$R/drawable-v21/launch_background.xml"; do
  cat > "$f" <<'X'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@android:color/white" />
    <item><bitmap android:gravity="center" android:src="@drawable/splash_logo" /></item>
</layer-list>
X
done
# پاشبنەمای سپی لە کاتی دەستپێکردن (نەک ڕەش/شین)
sed -i 's#?android:colorBackground#@android:color/white#' "$R/values/styles.xml" "$R/values-night/styles.xml"
sed -i 's#Theme.Black.NoTitleBar#Theme.Light.NoTitleBar#' "$R/values-night/styles.xml"
cd app
flutter pub get
# ژمارەی وەشان = ژمارەی دروستکردنی GitHub (بۆ ئاگادارکردنەوەی «وەشانی نوێ هەیە»)
BUILD="${GITHUB_RUN_NUMBER:-1}"
flutter build apk --release --build-number="$BUILD" --dart-define=APK_BUILD="$BUILD"
echo "{\"build\": $BUILD}" > build/app/outputs/flutter-apk/apk-version.json
