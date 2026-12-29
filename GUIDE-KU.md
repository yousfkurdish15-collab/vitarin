# ڕێنمایی تەواوی ئەپی ڤیتارین (Vitarin)

ئەم فایلە هەموو ئەو شتانە ڕوون دەکاتەوە کە بۆ هەڵگرتن، دووبارە دانانەوە و بڵاوکردنەوەی ئەپەکە پێویستن.

---

## ١. ناو ئەم zip ـە چییە؟

| ناو | چییە |
|---|---|
| `lib/` | هەموو کۆدی ئەپەکە (Flutter / Dart). دڵی ئەپەکە ئەمەیە. |
| `assets/images/` | لۆگۆ و وێنەکانی ناو ئەپ. |
| `pubspec.yaml` | ناوی ئەپ، وەشان (version) و ئەو پاکێجانەی ئەپەکە بەکاریان دەهێنێت. |
| `firestore.rules` | یاساکانی پاراستنی داتا (کێ چی دەبینێت و دەتوانێت بگۆڕێت). دەستی لە Firebase Console دادەنرێت. |
| `firebase-config.txt` | ناونیشانی پرۆژەی Firebase (`vitarin`). نهێنی نییە، دەکرێت لە کۆددا بێت. |
| `tools/make_options.py` | `firebase-config.txt` دەگۆڕێت بۆ `lib/firebase_options.dart` لە کاتی دروستکردندا. |
| `tools/build_android.sh` | ئەپی ئەندرۆید (APK) دروست دەکات. |
| `.github/workflows/deploy.yml` | GitHub بە ئۆتۆماتیکی ماڵپەڕەکە و APK ـەکە دروست دەکات و بڵاوی دەکاتەوە. |
| `CLAUDE.md` | هەموو بڕیارەکانی تۆ (خاوەن) بە ئینگلیزی، بۆ ئەوەی هەر پڕۆگرامساز یان Claude ـێکی تر بزانێت ئەپەکە چۆن کار دەکات. |
| `GUIDE-KU.md` | ئەم ڕێنماییە. |

**گرنگ:** داتای ئەپەکە (نەخۆشەکان، فایلەکان، پارە، تۆمارەکان) لە ناو zip ـەکەدا **نییە**. داتاکە لە Firebase ـدایە (پرۆژەی `vitarin`، ئەکاونتی Google ـی خۆت). zip ـەکە تەنها **کۆدی ئەپەکەیە**.

---

## ٢. سێ شوێنی گرنگ (ئەمانە بپارێزە)

1. **GitHub**: `yousfkurdish15-collab/vitarin` — کۆدەکە لێرەیە و هەر گۆڕانکارییەک ماڵپەڕەکە نوێ دەکاتەوە.
2. **Firebase Console**: https://console.firebase.google.com — پرۆژەی `vitarin`. ئەکاونتەکان، داتا و یاساکان لێرەن.
   - بەڕێوەبەر تەنها لە `admins/{uid}` دروست دەکرێت (لێرە، نەک لە ئەپەکەدا).
3. **ماڵپەڕ**: https://yousfkurdish15-collab.github.io/vitarin/
   - APK ـی ئەندرۆید: https://yousfkurdish15-collab.github.io/vitarin/vitarin.apk

پاسۆردی Google و GitHub ـەکەت بە هیچ کەس مەدە، و لە هیچ فایلێکدا مەینووسە.

---

## ٣. چۆن بە کۆپییەکی تر دەست پێ بکەیتەوە (ئەگەر GitHub نەما یان شوێنێکی تر)

### ڕێگای ئاسان (بێ کۆمپیوتەر، تەنها GitHub)
1. ئەکاونتێکی GitHub ـت هەبێت. **New repository** دروست بکە (بۆ نموونە `vitarin`).
2. ناوەڕۆکی zip ـەکە هەمووی بخە ناو repo ـکە (Add file → Upload files). فۆڵدەری `.github` ـیش لەبیر مەکە (ئەگەر شاراوە بوو، لە کۆمپیوتەر بیبینە).
3. Settings → Pages → Source: **GitHub Actions**.
4. هەر گۆڕانکارییەک، ماڵپەڕەکە بە ئۆتۆماتیکی دروست دەبێت. ناونیشانەکە دەبێتە `https://ناوی-ئەکاونت.github.io/vitarin/`.
5. لە Firebase Console → Authentication → Settings → **Authorized domains**، ناونیشانی نوێ (`ناوی-ئەکاونت.github.io`) زیاد بکە، ئەگینا چوونەژوورەوە کار ناکات.

### ڕێگای کۆمپیوتەر (بۆ پڕۆگرامساز)
1. Flutter دابەزێنە: https://docs.flutter.dev/get-started/install
2. لە فۆڵدەری zip ـەکەدا:
   ```
   flutter create --platforms=web,android,ios --project-name vitarin --org app.vitarin app
   rm -rf app/lib app/test
   cp -r lib assets pubspec.yaml app/
   python3 tools/make_options.py firebase-config.txt app/lib/firebase_options.dart
   cd app
   flutter pub get
   flutter run -d chrome        # تاقیکردنەوە لە Chrome
   flutter build web --release  # ماڵپەڕ (build/web)
   ```

### گۆڕینی پرۆژەی Firebase (ئەگەر پرۆژەیەکی نوێ دروست کرد)
1. Firebase Console → Add project → Web app زیاد بکە → کۆدی `firebaseConfig` کۆپی بکە و بیخە ناو `firebase-config.txt`.
2. Authentication → Email/Password و Email link چالاک بکە.
3. Firestore Database دروست بکە، ناوەڕۆکی `firestore.rules` کۆپی بکە بۆ Rules و Publish.
4. ئەکاونتی خۆت لە ئەپەکەدا تۆمار بکە، پاشان لە Firestore دۆکیومێنتی `admins/{uid ـی خۆت}` دروست بکە (هەر خانەیەک، بۆ نموونە `name`). ئێستا بەڕێوەبەریت.
   - تێبینی: داتای پرۆژە کۆنەکە خۆی نایەت؛ بۆ گواستنەوەی داتا پێویستت بە Blaze و «Export/Import» دەبێت.

---

## ٤. ئاگاداری گرنگ

- **یاساکان**: هەر کاتێک `firestore.rules` گۆڕا، دەبێت دەستی لە Firebase Console → Firestore → Rules دایبنێیت و Publish بکەیت. ماڵپەڕەکە خۆی ئەوە ناکات.
- **پلانی Spark (بەخۆڕایی)**: SMS، ئاگادارکردنەوەی Push، Storage (ڤیدیۆ) و کاتژمێری سێرڤەر نییە. کاتێک ئەپەکە بڵاو دەکەیتەوە، بڕۆ بۆ **Blaze** (پارە بەپێی بەکارهێنان؛ بۆ ئەپێکی بچووک زۆر کەمە). پاشان `smsVerificationEnabled` لە کۆددا دەکرێتە `true`.
- **پاشەکەوتی داتا (Backup)**: لە Blaze، Firestore → Backups چالاک بکە (یان «Export» بۆ Google Cloud Storage). لە Spark ئەمە نییە، بۆیە هێشتا هیچ backup ـێکی داتا نییە.
- **پاسۆرد و نهێنی** لە کۆددا دامەنێ. `firebase-config.txt` نهێنی نییە، ئاساییە.

---

## ٥. ئەپی ئەندرۆید و Play Store

### APK بۆ تاقیکردنەوە (ئێستا ئامادەیە)
- هەر جارێک GitHub ماڵپەڕەکە دروست دەکات، APK ـیش دروست دەکات:
  https://yousfkurdish15-collab.github.io/vitarin/vitarin.apk
- لە مۆبایل دایبەزێنە → دەیکەیتەوە → «Install unknown apps» ڕێگە پێبدە → Install.
- ئەم APK ـە بە کلیلی تاقیکردنەوە (debug) واژوو کراوە: بۆ خۆت و ستاف باشە، بەڵام **بۆ Play Store نابێت**.

### بۆ Play Store (پێویستە)
1. **ئەکاونتی Google Play Console**: https://play.google.com/console — ٢٥ دۆلار یەک جار.
   - ئەکاونتی کەسی نوێ: پێش بڵاوکردنەوە دەبێت ١٢ کەس ١٤ ڕۆژ تاقی بکەنەوە (closed testing). ئەکاونتی کۆمپانیا (Organization) ئەمەی ناوێت، بەڵام D-U-N-S Number ـی دەوێت.
2. **لە Firebase**: Project settings → Add app → **Android** → package name: `app.vitarin.vitarin` → `google-services.json` دابەزێنە (بۆ پڕۆگرامسازەکە). ئەمە باشترە لە بەکارهێنانی ڕێکخستنی وێب لە ئەندرۆید.
3. **کلیلی واژوو (upload key)**: یەک جار دروست دەکرێت و **هەرگیز ونی مەکە** (کۆپییەک لە شوێنێکی پارێزراو). ئەگەر ون بوو، دەبێت داوا لە Google بکەیت بیگۆڕێت.
   ```
   keytool -genkey -v -keystore vitarin-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
4. دروستکردنی فایلی Play Store: `flutter build appbundle --release` → `app-release.aab` (بە کلیلەکەت واژوو کراو).
5. لە Play Console پێویستە:
   - ناو، وەسف، ئایکۆن ٥١٢×٥١٢، وێنەی شاشە (لانیکەم ٢)، وێنەی سەرەوە ١٠٢٤×٥٠٠.
   - **Privacy Policy** (پەڕەیەکی وێب کە دەڵێت چ داتایەک کۆ دەکەیتەوە: ناو، ژمارە، شوێن، زانیاری تەندروستی، و چۆن دەیپارێزیت).
   - **Data safety** فۆرم: شوێن، دەنگ، وێنە، زانیاری تەندروستی.
   - **Health apps declaration**: ئەپەکە زانیاری تەندروستی هەیە، بۆیە ئەم فۆرمە پڕ دەکرێتەوە.
   - ئەکاونتێکی تاقیکاری (ژمارە + پاسۆرد) بۆ پشکنەری Google.
   - ڕێگەی سڕینەوەی ئەکاونت لە ناو ئەپ (هەیە: پڕۆفایل → سڕینەوەی ئەکاونت) و لینکێکی وێب بۆ داواکردنی سڕینەوە.

### بۆ App Store (ئایفۆن)
1. **Apple Developer Program**: https://developer.apple.com/programs — ٩٩ دۆلار ساڵانە.
2. **Mac ـێک** و Xcode پێویستە (یان خزمەتگوزاری هەوری وەک Codemagic کە Mac ـی هەیە).
3. لە Firebase: Add app → **iOS** → bundle id `app.vitarin.vitarin` → `GoogleService-Info.plist`.
4. لە `ios/Runner/Info.plist` ڕوونکردنەوەی دەسەڵاتەکان: شوێن (`NSLocationWhenInUseUsageDescription`)، مایکرۆفۆن (`NSMicrophoneUsageDescription`)، کامێرا و وێنەکان (`NSCameraUsageDescription`، `NSPhotoLibraryUsageDescription`).
5. `flutter build ipa` → لە Xcode/Transporter بینێرە بۆ App Store Connect → TestFlight → Review.
6. Apple هەمان شتەکانی Google دەوێت: Privacy Policy، App Privacy، سڕینەوەی ئەکاونت، ئەکاونتی تاقیکاری.

### پێش بڵاوکردنەوە (هەردووکیان)
- بڕۆ بۆ **Blaze** و SMS + Push چالاک بکە.
- یاساکان بە دواین وەشان دابنێ.
- لە App/Play بە زمانی کوردی، عەرەبی و ئینگلیزی وەسف بنووسە.
