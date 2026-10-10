# ڤیتارین — ئەنجامی پشکنینی تەواو

بەروار: ٤ی ئۆکتۆبەری ٢٠٢٦

## کورتەی دۆخ
ئەم پڕۆژەیە وەشانی پێشکەوتووی ڕووکاری Flutter و بنەمای Firebase ـە، بەڵام بەڵگەی پێویست نییە بڵێین ئامادەی بەکارهێنانی ڕاستەقینەیە. Flutter/Dart SDK، Android/iOS toolchain و Firebase Emulator لەم ژینگەیەدا بەردەست نەبوون؛ بۆیە build و تاقیکردنەوەی runtime نەکراون.

## ئەنجامی پشکنینەکان
- `functions/index.js`: پشکنینی syntax بە `node --check` سەرکەوتوو بوو.
- JSON: `firebase.json`، `firestore.indexes.json`، `android/app/google-services.json` و `functions/package.json` بە دروستی parse بوون.
- Firebase project ID و Android package name لە `google-services.json` هەیە؛ بەڵام ئەمە بەڵگەی build یان چوونەژوورەوەی سەرکەوتوو نییە.
- Native Android scaffold ـی تەواو و iOS project لە ZIP ـەکەدا نییە؛ تەنها `google-services.json` لە ژێر `android/` دیارە.
- پشکنینی کۆد نیشانی دا داتای زۆر لە `SharedPreferences`/local state ـەوە بەڕێوە دەچێت، لە کاتێکدا Cloud Functions چاوەڕێی داتای Firestore ـی ڕاستەقینە دەکات.

## کێشە گرنگەکان

### P0 — پێش هەر بڵاوکردنەوەیەک
1. **ڕێگای دووبارەی پەسەندکردنی تۆمار:** کلایەنت بە batch دۆخی داواکاری و user دەگۆڕێت، لە هەمان کاتدا callable `reviewRegistration` لە Cloud Functions هەیە. دەبێت تەنها callable یەک ڕێگای پەسەندکراو بێت و کلایەنت نەیتوانێت role/status ـی بەکارهێنەر ڕاستەوخۆ بگۆڕێت.
2. **Workflow ـی داواکاری ناڕێکە:** `assignServiceRequest` زۆربەی گۆڕانکارییەکانی assignment، staff ID و deadline تەنها لە local state دەنووسێت؛ Cloud Function ـی کاتی وەڵامدانەوە لە Firestore دەگەڕێت. بۆیە timeout و ئاگادارکردنەوە لە دۆخی ئێستا بە شێوەی متمانەپێکراو کار ناکەن.
3. **سەردانەکان و کارکردنی کلینیکی:** `visits` و تۆمارەکانی کار لە هەندێ شوێن تەنها local ـن، بەڵام Cloud Function بۆ auto-close لە `visits` ـی Firestore دەگەڕێت. داخستنی خۆکار و بەڵگەی کار پێویستیان بە یەکخستنی backend هەیە.
4. **Storage Rules بۆ دۆکیومێنتی پزیشکی بەس نین:** بەشی `/patients/{uid}` تەنها خاوەن UID و manager/admin دەبینێت؛ ستافی دیاریکراو بۆ سەردان/پرونده ڕێگەی پێویستی نییە. لە لایەکی تر، ڕێساکانی دۆکیومێنت دەبێت بە case/assignment و جۆری فایل ببەسترێن، نەک تەنها UID.
5. **Firestore profile privacy:** admin دەتوانێت هەموو دۆکیومێنتی `/users` بخوێنێتەوە؛ ئەمە زانیاری زیاتر لە سنووری بنەڕەتیی پێناسەکراوی admin دەدات. باشترە زانیاریی ناسنامەی کورت لە زانیاریی پزیشکی و تایبەتی جیا بکرێتەوە.
6. **تاقیکردنەوەی Rules نییە:** هیچ تاقیکردنەوەی emulator بۆ patient/staff/admin/manager، داواکاری، پەسەندکردن، lab results، storage و accounting ئەنجام نەدراوە. هیچ rules ـێک نابێت بڵاو بکرێتەوە تا ئەم تاقیکردنەوانە سەرکەوتوو بن.

### P1 — پێش تاقیکردنەوەی بەکارهێنەر
7. **Firebase Auth و تۆمارکردن:** هەژمار و profile و registration request لە چەند هەنگاوێکدا دروست دەبن؛ ئەگەر هەنگاوێک بشکێت، دەتوانێت هەژماری orphan دروست بێت. پێویستە recovery/retry workflow و پاککردنەوەی دۆخی نیمچە تەواو تاقی بکرێتەوە.
8. **Google Sign-In:** client ID ـی web لە build-time ـەوە وەردەگیرێت؛ لە config ـی ئێستا بەتاڵە. Google login تا دانانی OAuth client ID و تاقیکردنەوەی device پشتڕاست ناکرێتەوە.
9. **Phone OTP:** callback ـەکانی OTP و automatic verification تاقی نەکراونەتەوە. لە هەڵەی ناردنی کۆد، retry، resend، و کۆدی نادروست/بەسەرچوو تاقیکردنەوە پێویستە.
10. **FCM:** لە startup ـدا token پێش چوونەژوورەوە وەردەگیرێت؛ لەو کاتەدا `currentUser` لەوانەیە بەتاڵ بێت، و token نوێکردنەوەی دوای login پشتڕاست نەکراوەتەوە. notification ـی ئامێر و refresh ـی token تاقی بکرێتەوە.
11. **دەسەڵات لە callable:** `sendWhatsAppMessage` ڕۆڵی manager/admin دەبینێت بەڵام status ـی approved پشتڕاست ناکاتەوە. WhatsApp لە پێداویستییەکانی ئێستا دواخراوە؛ پێش چالاککردنی، authorization، rate limit و validation زیاد بکرێت.
12. **سنووری نووسین:** `saveDocument` function ـێکی گشتییە کە collection ـی وەرگیراو دەنووسێت. بەهۆی Rules دەبێت بە collection و action ـی دیاریکراو سنووردار بکرێت، یان لە service ـەکاندا لاببرێت.
13. **پەیوەندی بە نرخ و حسابداری:** `accounting` لە Rules ـدا تەنها manager دەتوانێت بنووسێت، بەڵام بەشی بەکارهێنەر زۆربەی حسابەکان لە local state هەڵدەگرێت. پێویستە ledger ـی backend و audit trail دروست بکرێت؛ بە تایبەتی بۆ پارەی وەرگیراو، قەرزی تاقیگە و قازانج.
14. **داتای local و sync:** بەکارهێنانی local state/SharedPreferences نابێت وەک سەرچاوەی ڕاستی بۆ داتای پزیشکی، assignment، حسابداری و history بەکاربهێنرێت. sync/offline conflict و پاککردنەوەی cache پێویستیان بە دیزاینی جیاواز هەیە.

## چاکسازییەکی بچووک لەم وەشانە
دووبارەنووسینی asynchronous بۆ `registrationRequests` لە `addRequest` لابرا؛ چونکە فۆڕمی تۆمارکردن خۆی `saveRegistrationRequest` بانگ دەکات و ئەو دوو نووسینە دەتوانیان یەک دۆکیومێنت بە ناڕێکی overwrite بکەن. ئەمە تەنها چارەسەری یەک race condition ـە، نەک چارەسەری تەواوی workflow.

## ئەوەی لەسەر ئامێر/هەژماری تۆ دەبێت بکرێت
1. پێش هەر گۆڕانکارییەک، backup ـی Firebase بگرە؛ هیچ rules/function ـێک هێشتا deploy مەکە.
2. دەبێت پڕۆژەکە لە cloud build environment ـێکدا بە Flutter SDK تەواو بکرێت و `flutter pub get`, `flutter analyze`, `flutter test` و Android release build جێبەجێ بکرێن.
3. پاش دروستکردنی test project/ emulator، Rules و Functions بە هەژمارە تاقیکارییەکانی patient/staff/admin/manager تاقی بکرێنەوە.
4. تەنها ئەو کاتەی ئەنجامی build و tests سەرکەوتوو بوون، لە Firebase Console ـدا deploy بکە؛ کلیل/OTP/پارۆڵ هیچکات لە چات مەبنێرە.
5. لە مۆبایلەکەت تاقی بکەوە: registration → manager approval → login، ناردنی service request → assign → accept/reject → visit close، lab result approval، notification، و هەموو role permissions.

## سنووری پشکنین
ئەمە پشکنینی دەقی کۆد، ڕێساکان، پێکهاتە و syntax ـە. بەهۆی نەبوونی Flutter SDK، Firebase Emulator و دەسەڵاتی پڕۆژەی Firebase، هیچ build، integration test، deploy، یان تاقیکردنەوەی ڕاستەقینەی Auth/Firestore/Storage نەکراوە.


## پەچێکی پاراستنی زیادە لە ٤ی ئۆکتۆبەری ٢٠٢٦
- `reviewRegistration` لە Flutter ـەوە ئێستا تەنها callable ـی backend بانگ دەکات؛ کلایەنت چیتر ڕاستەوخۆ role/status و audit log ناگۆڕێت.
- Firestore Rules نووسینی `registrationRequests` لەلایەن کلایەنتەوە قەدەغە دەکات؛ Cloud Functions Admin SDK ڕێگای server-side ـە.
- Cloud Function ـی پەسەندکردن transaction بەکاردەهێنێت، دۆخی pending و دۆخی profile پشکنین دەکات، ڕۆڵی داواکراو سنووردار دەکات و manager لە تۆمارکردنی خۆکارانە قەدەغە دەکات.
- callable ـی WhatsApp لەم وەشانەدا لابراوە چونکە ئەم تایبەتمەندییە بۆ قۆناغی دواتر دواخراوە.
- `cloud_functions` بۆ Flutter زیاد کراوە.

**پشکنینی پێویست پێش deploy:** `npm install` و `node --check functions/index.js`، `flutter pub get`, `flutter analyze`, Rules emulator tests. ئەمانە لەم ژینگەیەدا جێبەجێ نەکراون؛ بۆیە ئەم پەچە پاراستنی بنەڕەتی باشتر دەکات، بەڵام بە تەنها بەڵگەی ئامادەبوونی production نییە.
