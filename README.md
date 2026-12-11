# DFKZ Finder (Flutter) — المرحلتان 1 و 2

## التشغيل لأول مرة

1. ثبّت Flutter (3.22 أو أحدث) و Android Studio، ثم تأكد بـ `flutter doctor`.
2. أنشئ مشروعًا جديدًا:

   ```
   flutter create --project-name dfkz_finder --org com.dfkz dfkz_finder
   ```
3. استبدل داخل المشروع الجديد:
   - ملف `pubspec.yaml`
   - مجلد `lib/` كاملًا
4. احذف ملف الاختبار الافتراضي `test/widget_test.dart` (يشير إلى `MyApp` غير الموجود).
5. أضف صلاحية الإنترنت في `android/app/src/main/AndroidManifest.xml`
   قبل وسم `<application`:

   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   ```
6. نفّذ:

   ```
   flutter pub get
   flutter run --dart-define=ARABY_KEY=مفتاحك_هنا
   ```

## بناء APK (الطريقة السريعة)

من مجلد المشروع، وبعد تثبيت Flutter وAndroid Studio:

```
python tools/build_apk.py --key مفتاحك_هنا
```

السكربت ينفّذ كل شيء تلقائيًا: ينشئ مجلد `android/` إن لم يكن موجودًا، ويضيف صلاحية الإنترنت
واسم التطبيق، وينشئ مفتاح التوقيع (`android/app/dfkz-release.jks`)، ويولّد الأيقونة وشاشة البداية،
ثم يبني الـ APK في `build/app/outputs/flutter-apk/`. الملف المناسب لمعظم الهواتف:
`app-arm64-v8a-release.apk`. أضف `--single-apk` للحصول على ملف واحد يعمل على كل الأجهزة.

> **مهم:** انسخ `android/app/dfkz-release.jks` و`android/key.properties` إلى مكان آمن.
> إن ضاعا فلن تستطيع تحديث التطبيق فوق النسخة المثبّتة. ولا ترفعهما إلى GitHub.

### بدون تثبيت Flutter: GitHub Actions

1. ارفع المشروع كاملًا إلى مستودع GitHub خاص.
2. في Settings → Secrets → Actions أضف `ARABY_KEY`.
   (اختياري للتوقيع: `KEYSTORE_BASE64` و`KEYSTORE_PASSWORD` و`KEY_ALIAS` و`KEY_PASSWORD`.)
3. من تبويب Actions شغّل **Build APK**، ثم نزّل الملف من Artifacts.

بدون أسرار التوقيع يُوقَّع الـ APK بمفتاح debug: يُثبَّت عادي، لكن لا يصلح للنشر.

### الأمر اليدوي (إن أردت)

```
flutter build apk --release --split-per-abi --dart-define=ARABY_KEY=مفتاحك_هنا
```

> المفتاح لا يُكتب داخل الكود. تذكّر أنه يبقى قابلًا للاستخراج من الـ APK،
> لذا الأفضل لاحقًا وضعه في سيرفر وسيط.

## ما تم إنجازه

- **المرحلة 1**: النماذج (`data/models.dart`) وطبقة الـ API (`data/api_service.dart`)
  والحالة (`providers/providers.dart`).
- **المرحلة 2**: الشاشة الرئيسية (بحث + فلتر + تحميل صفحات) وشاشة التفاصيل
  (معلومات + تريلر + سيرفرات الفيلم + المواسم).

## ملاحظات

- اسم حقل صورة الملصق غير موجود في الأداة الأصلية، لذلك يجرّب الكود
  `poster` و`image` و`poster_url` و`cover` و`thumbnail`. إن كانت الصور لا تظهر،
  شغّل `python movie.py -i 11247 --debug` وانظر اسم الحقل الفعلي ثم عدّله في
  `Work.fromJson`.
- **المرحلة 3**: شاشة الحلقة (`screens/episode_screen.dart`) تعرض سيرفرات الحلقة مع أزرار
  السابقة/التالية، وتُفتح من قائمة حلقات الموسم أو بالمعرّف من الشريط العلوي.
  عنصر السيرفر المشترك في `widgets/server_tile.dart` (ضغطة = فتح، ضغطة مطولة = نسخ الرابط).
- **المرحلة 4**: المشغّل الداخلي (`screens/player_screen.dart`). الضغط على سيرفر يشغّله داخل التطبيق:
  - رابط ينتهي بـ `.mp4 / .m3u8 / .mkv / .webm / .mov / .m4v / .mpd` ← مشغّل أصلي (chewie).
  - أي رابط آخر (صفحة embed) ← WebView مع تدوير الشاشة وملء الشاشة، ويمنع القفز لمواقع أخرى (إعلانات).
  - زر «فتح في تطبيق خارجي» متاح دائمًا كخيار احتياطي.

### إعدادات أندرويد إضافية للمشغّل

في `android/app/src/main/AndroidManifest.xml` على وسم `<application`:

```xml
android:usesCleartextTraffic="true"
```

(مطلوب إن كانت بعض الروابط `http://` وليست `https://`.)

وفي `android/app/build.gradle` (أو `build.gradle.kts`) تأكد أن `minSdk` لا يقل عن 21 (الافتراضي في Flutter الحديث).
