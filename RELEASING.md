# إصدار نسخة أندرويد جديدة (Releases)

التوزيع العام للتطبيق يتم عبر **GitHub Releases** في هذا المستودع:

- صفحة التنزيل الثابتة: <https://github.com/Enderknght159/Raqim_Frontend/releases/latest>
- رابط مباشر ثابت (arm64، معظم الهواتف): <https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/raqim-android-arm64-v8a.apk>
- رابط مباشر ثابت (armeabi-v7a، الهواتف القديمة 32-بت): <https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/raqim-android-armeabi-v7a.apk>

كل إصدار جديد ينشر نفس أسماء الملفات (بدون رقم النسخة في الاسم)، لذلك تبقى الروابط أعلاه صالحة دائمًا وتشير تلقائيًا إلى آخر إصدار.

## إصدار تحديث (الطريقة التلقائية — GitHub Actions)

1. ارفع رقم النسخة في `pubspec.yaml` (يجب زيادة رقم البناء `+N`، وليس اسم النسخة فقط):
   ```yaml
   version: 1.0.1+2
   ```
2. اعمل commit وpush إلى `master`.
3. أنشئ وسمًا جديدًا وارفعه:
   ```sh
   git tag v1.0.1
   git push origin v1.0.1
   ```
4. سير العمل `.github/workflows/android-release.yml` سيبني تلقائيًا:
   - `raqim-android-arm64-v8a.apk`
   - `raqim-android-armeabi-v7a.apk`
   - `SHA256SUMS.txt`
   ثم ينشئ الإصدار وينشر الملفات عليه (أو يستبدلها إن كان الإصدار موجودًا).
5. بعد انتهاء التشغيل عدّل ملاحظات الإصدار من صفحة GitHub Releases إذا أردت إضافة «الجديد في هذا الإصدار».

يمكن أيضًا تشغيل نفس سير العمل يدويًا من تبويب Actions (workflow_dispatch) بإدخال اسم وسم موجود.

## التوقيع والمفتاح (مهم جدًا)

- المفتاح الخاص بالإصدار **لا يوجد داخل المستودع** (مستبعد في `.gitignore`) ويجب نسخه احتياطيًا في مكان آمن؛ فقدانه يعني عدم القدرة على تحديث التطبيقات المثبتة.
- مكانه المحلي: `..\..\android-signing\raqim-release.jks` مع `key.properties` في نفس المجلد (ونسخة منه في `android/key.properties` للبناء المحلي فقط).
- الأسرار المطلوبة في GitHub (Settings → Secrets and variables → Actions) وهي مضبوطة بالفعل:
  - `ANDROID_KEYSTORE_BASE64` — ملف `raqim-release.jks` بترميز Base64
  - `ANDROID_KEY_ALIAS`
  - `ANDROID_KEY_PASSWORD`
  - `ANDROID_STORE_PASSWORD`
- بصمة شهادة التوقيع SHA-256: `BB:E9:9F:D1:45:DE:4A:0C:85:CA:81:5E:5C:33:D2:39:44:82:8A:27:C7:9C:72:CD:46:22:1A:C5:9B:71:16:6E`

## البناء المحلي (بديل عن Actions)

```sh
flutter pub get
flutter build apk --release --split-per-abi
mkdir -p release-assets
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk release-assets/raqim-android-arm64-v8a.apk
cp build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk release-assets/raqim-android-armeabi-v7a.apk
(cd release-assets && sha256sum *.apk > SHA256SUMS.txt)
gh release create v1.0.1 release-assets/* \
  --title "رقيم 1.0.1" --notes-file .github/release-notes.md
```

## قواعد لا تخالفها

- **لا تنشر APK عالمي (universal)** بعد الآن: بناء `--split-per-abi` يعطي لكل معمارية `versionCode` مختلفًا (armv7: 1000+N، arm64: 2000+N). النشر المختلط قد يجعل التحديث يفشل كـ«تخفيض إصدار». انشر دائمًا نفس ملفي arm64 وarmeabi-v7a.
- **لا ترفع `android/key.properties` ولا أي `*.jks`** إلى Git.
- **ارفع رقم البناء `+N`** في `pubspec.yaml` مع كل إصدار، وإلا لن يقبل أندرويد التثبيت فوق النسخة القديمة.
- حافظ على أسماء الملفات: `raqim-android-arm64-v8a.apk` و`raqim-android-armeabi-v7a.apk` و`SHA256SUMS.txt`.
