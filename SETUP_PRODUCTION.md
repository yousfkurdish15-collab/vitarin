# ڤیتارین — ڕێکخستنی وەشانی ڕاستەقینە

## دۆخی پڕۆژە
کۆدی ئەپ و بنەمای Firebase/Cloud Functions لە repository ـدا ئامادە کراوە. ئەو شتانەی خوارەوە تەنها بە هەژمار و مۆڵەتی خاوەن پڕۆژە پەیوەستن و نابێت کلیلە نهێنییەکان لە کۆد دابنرێن.

ئەم پڕۆژەیە بۆ Firebase/Cloud Functions ئامادە کراوە. کلیل و زانیاری نهێنی لە کۆدەکە دانەنراوە.

## 1) Firebase
1. پڕۆژەیەکی Firebase دروست بکە.
2. Android و iOS app بە هەمان Firebase project زیاد بکە.
3. Firebase Authentication ـدا Phone، Email/Password و Google چالاک بکە.
4. Firestore و Storage چالاک بکە.
5. `firestore.rules` و `storage.rules` جێبەجێ بکە.
6. Firebase CLI و FlutterFire CLI دامەزرێنە، پاشان لە ڕەگی پڕۆژە:
   `flutterfire configure`
7. `lib/firebase_options.dart` بە فایلە دروستکراوەکە دروست بکە.

## 2) پەیوەندییەکانی ئەپ
ئەم پڕۆژەیە پشتیوانی کۆدەیی بۆ:
- Firebase Authentication
- Firestore
- Storage
- Firebase Cloud Messaging
- ئاگادارکردنەوەی ناوخۆی مۆبایل
- Google Sign-In
- Google Maps

Firebase بە Flutter پێویستی بە `firebase_options.dart` و `flutterfire configure` هەیە. بڕوانە ڕێنمایی فەرمی Firebase. 

## 3) SMS/OTP
OTP ـی ژمارەی مۆبایل لە Firebase Phone Authentication ـە. پێویستە Phone provider لە Firebase Authentication چالاک بکرێت و پڕۆژەکە بە شێوەی دروست بۆ Android/iOS ڕێکبخرێت.

## 4) Google
Google Sign-In لە Firebase Authentication چالاک بکە و OAuth client ـەکان بۆ Android/iOS/Web دروست بکە. SHA-1/SHA-256 ـی Android signing certificate ـەکان زیاد بکە.

## 5) نەخشە
Google Maps API key پێویستە. بۆ Android Maps SDK و بۆ iOS Maps SDK چالاک بکە و key ـەکان بە package/application restriction سنووردار بکە.

## 6) ئاگادارکردنەوە
FCM بۆ Android/iOS بەکاردێت. بۆ iOS پێویستی بە Push Notifications و Background Modes لە Xcode و APNs authentication key هەیە.

## 7) پاراستن
App Check بۆ Android بە Play Integrity و بۆ Apple بە App Attest/DeviceCheck دابنێ. سەرەتا metrics چاودێری بکە، پاشان enforcement چالاک بکە.

## 8) Cloud Functions
لە `functions/`:
```bash
npm install
firebase deploy --only functions
```

Functions ـەکان:
- گەڕاندنەوەی داواکاری کات‌تێپەڕیوەکان بۆ بەڕێوبەر.
- داخستنی خۆکاری سەردانەکان دوای ١٥ خولەک.
- ئاگادارکردنەوەی بەڕێوبەر لە تۆمارکردنی نوێ.
- پەیوەندیی ئامادەی WhatsApp Cloud API بۆ دواتر.

## 9) WhatsApp
Token ـی WhatsApp نابێت لە Flutter یان Git دابنرێت. لە Firebase Secret Manager دابنێ:
```bash
firebase functions:secrets:set WHATSAPP_ACCESS_TOKEN
```
و `WHATSAPP_PHONE_NUMBER_ID` وەک config parameter دابنێ.

## 10) کلیلەکان
هیچ API key، service-account private key، WhatsApp token یان APNs private key لە repository دانەمەزرێت.

## 11) Build
پاش دانانی Flutter SDK:
```bash
flutter pub get
flutterfire configure
flutter analyze
flutter test
flutter build apk --release
```
بۆ iOS:
```bash
flutter build ipa --release
```

## ئەو زانیارییەی لە خاوەن پڕۆژە پێویستە
- Firebase project
- Android application ID/package name
- iOS bundle ID
- Google Maps API keys
- Android SHA-1/SHA-256
- Apple Developer/APNs key
- Google OAuth configuration
- WhatsApp Business/Meta credentials (تەنها کاتێک WhatsApp دەستپێدەکەین)

## 12) ژمارەی تۆمارەکان
لە ئاستی ناوخۆیی سنووری ٢٠٠٠ تۆمار هەیە بۆ cache/پڕۆتۆتایپ. لە وەشانی ڕاستەقینە، Firestore داتای سەرەکییە؛ نابێت تەنها مۆبایل سەرچاوەی داتا بێت. ئەمە بۆ ئەوەیە گۆڕانکارییەکان لە چەند ئامێر و بەکارهێنەرێکەوە هاوکات کار بکەن.

## 13) داتای پزیشکی
ڕێگاکانی Firestore و Storage بە role/permission سنووردار کراون. زانیاریی هەستیاری نەخۆش نابێت بە notification body یان URL ـی گشتی بنێردرێت.

## 14) پشکنینی کۆتایی و بڵاوکردنەوە
لە کۆتایی ڕێکخستنەکان:
```bash
flutter pub get
flutterfire configure
flutter analyze
flutter test
firebase deploy --only firestore:rules,storage,functions
flutter build appbundle --release
```
بۆ iOS، build و signing لە macOS/Xcode پێویستە.

تێبینی: ئەم ژینگەی کارکردنە Flutter SDK و Android/iOS SDK ـی تێدا نییە، بۆیە build ـی مۆبایل لێرە نەتوانرێت پشتڕاست بکرێتەوە. ئەمە کێشەی کۆدەکە نییە؛ پێویستیی ژینگەی build ـە.
