# تطبيق رقيم — نسخة الأندرويد (Release)

> هذه الصفحة تحتوي دائمًا على **أحدث نسخة مستقرة** من تطبيق رقيم للجوال.
> آخر تحديث للنسخة يُنشَر تلقائيًا عبر GitHub Actions عند إصدار وسم جديد (`v*`).

## أي ملف أُنزّل؟

| الملف | لمن؟ | الحجم تقريبًا |
|---|---|---|
| `raqim-android-arm64-v8a.apk` | **الهواتف الحديثة (معظم الهواتف)** — ابدأ بهذا الملف | ‎33 MB |
| `raqim-android-armeabi-v7a.apk` | الهواتف القديمة (32-بت)، أو إذا ظهر أن التطبيق غير متوافق مع جهازك | ‎30 MB |
| `SHA256SUMS.txt` | بصمات التحقق من سلامة الملفات | — |

> لماذا ملفان وليس ملفًا واحدًا؟ حتى يكون حجم التنزيل ~30 ميجابايت بدل ~90 ميجابايت — أسرع بكثير مع الإنترنت البطيء.

## التثبيت والتحديث

- يتطلب **أندرويد 7.0 (API 24) أو أحدث**.
- اسم الحزمة: `app.raqim.mobile`.
- **للتحديث من نسخة سابقة:** نزّل ملف الـ APK الجديد وثبّته فوق القديم مباشرة — بياناتك تبقى كما هي. لا تحذف التطبيق أولًا.
- التحديث يعمل فقط عبر نفس نوع الملف (arm64 مع arm64، وarmeabi-v7a مع armeabi-v7a).
- إن كانت مثبتة نسخة تجريبية قديمة موقّعة بمفتاح debug (قبل 2026-12-26) فاحذفها مرة واحدة ثم ثبّت هذه النسخة.
- عند التثبيت من خارج متجر Play: فعّل «السماح بالتثبيت من هذا المصدر» لمدير الملفات/المتصفح.

## روابط ثابتة (تشير دائمًا إلى أحدث نسخة)

- صفحة الإصدارات: <https://github.com/Enderknght159/Raqim_Frontend/releases/latest>
- تنزيل مباشر (arm64 — المُوصى به): <https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/raqim-android-arm64-v8a.apk>
- تنزيل مباشر (armeabi-v7a): <https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/raqim-android-armeabi-v7a.apk>
- بصمات الملفات: <https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/SHA256SUMS.txt>

هذه الروابط لا تتغير مع الإصدارات الجديدة، لأن كل إصدار ينشر الملفات بنفس الأسماء.

## استئناف التحميل (للإنترنت البطيء)

استضافة GitHub Releases تدعم **استئناف التنزيل** (HTTP Range / `206 Partial Content`)، أي أن التحميل المنقطع يكمل من حيث توقف بدل البدء من الصفر:

- **المتصفح:** من صفحة التنزيلات اضغط «إعادة المحاولة / استئناف» بدل البدء من جديد.
- **curl:** `curl -L -C - -o raqim-android-arm64-v8a.apk "https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/raqim-android-arm64-v8a.apk"`
- **aria2:** `aria2c -c -x 4 -s 4 "https://github.com/Enderknght159/Raqim_Frontend/releases/latest/download/raqim-android-arm64-v8a.apk"`

## التحقق من السلامة (اختياري)

قارن بصمة SHA-256 للملف مع `SHA256SUMS.txt`:

- Windows: `certutil -hashfile raqim-android-arm64-v8a.apk SHA256`
- Linux/macOS: `sha256sum raqim-android-arm64-v8a.apk`

## التوقيع

جميع الملفات موقّعة بمفتاح الإصدار الرسمي لرقيم (APK Signature Scheme v2). بصمة شهادة التوقيع SHA-256:

```text
BB:E9:9F:D1:45:DE:4A:0C:85:CA:81:5E:5C:33:D2:39:44:82:8A:27:C7:9C:72:CD:46:22:1A:C5:9B:71:16:6E
```
