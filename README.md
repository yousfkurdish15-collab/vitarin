# ڤیتارین — کۆمەڵگەی چاودێری و تەندروستی

ئەم وەشانە بنەمای پڕۆژەی Flutter + Firebase + Cloud Functions ـە.

## بەشە ئامادەکراوەکان
- ڕووکاری نەخۆش و ستاف و بەڕێوبەر
- ڕێکخستنی خزمەتگوزاری و دەسەڵاتەکان
- داواکارییەکان و دابەشکردنی ستاف
- کۆنترۆڵی کاتی وەڵامدانەوە و داخستنی خۆکاری سەردان
- تۆمارەکان و سنووری cache ـی ٢٠٠٠ تۆمار
- Firebase Authentication / Firestore / Storage / Messaging / App Check
- Google Sign-In و Google Maps بنەمایی
- Cloud Functions بۆ workflow، تۆمارکردنی نوێ و WhatsApp API
- Firestore و Storage Security Rules و Audit Log

## پێش بڵاوکردنەوە
پڕۆژەکە پێویستی بە Firebase Project و کلیلەکانی خاوەن پڕۆژە، Google Maps، Google OAuth، Apple/APNs بۆ iOS، و Meta/WhatsApp ئەگەر WhatsApp چالاک بکرێت هەیە.

Flutter SDK و Android/iOS build tools دەبێت لە ژینگەی build دامەزرابن. پاش دانانی `firebase_options.dart`:

```bash
flutter pub get
flutterfire configure
flutter analyze
flutter test
firebase deploy --only firestore:rules,storage,functions
flutter build appbundle --release
```

بۆ iOS:
```bash
flutter build ipa --release
```
