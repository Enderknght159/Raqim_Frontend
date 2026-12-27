# TYPOGRAPHY — قاعدة الأحجام والخطوط في رقيم

> **الحالة:** ملزِمة لكل شاشة وويدجت في `raqim/`.
> **المصدر الوحيد للحقيقة في الكود:** `raqim/lib/core/theme/raqim_type.dart` (`RaqimType`).
> **الخط:** `Baloo Bhaijaan 2` (أوزان 400 / 500 / 600 / 700 / 800) من `raqim/assets/fonts/`.
> **الاختبار:** `raqim/test/raqim_type_test.dart` — أي تعديل على الجدول يجب أن يعدّل الاثنين معًا.

---

## 1) القاعدة في سطور

1. **كل حجم نص هو قيمة ثابتة بوحدة logical px** مأخوذة من `RaqimType` — لا تُحسب أبدًا من عرض الشاشة (`MediaQuery.size.width`) ولا من `devicePixelRatio` ولا من نسبة أبعاد الشاشة.
2. **التخطيط وحده هو الذي يتفاعل مع العرض** عبر `AppBreakpoints` (`raqim/lib/core/config/app_breakpoints.dart`): الشاشة الضيقة تأخذ عددًا أقل من الأعمدة أو تنقّلًا سفليًا، ولا يصغر النص.
3. **مقياس نص النظام محصور عالميًا بين `0.9` و `1.3`** عبر `RaqimType.clampScaler` المطبَّق في `builder` الخاص بـ `MaterialApp.router` داخل `raqim/lib/app.dart`. لا تكرر الحصر في الشاشات.
4. **لا يُكتب `fontSize:` رقمًا يدويًا في أي شاشة.** استخدم `RaqimType.styleOf(...)` أو `Theme.of(context).textTheme.*`.
5. **الوزن من العائلة المعتمدة فقط:** `w600` للنصوص، `w700` للتسميات الصغيرة، `w800` للعناوين والأزرار.

---

## 2) جدول الأحجام الكامل (مطابق لـ `RaqimType.all`)

| الرمز (Token) | px | الوزن | height | الاستخدام | Material mapping (`textTheme`) |
|---|---:|---:|---:|---|---|
| `display` | 34 | w800 | 1.2 | عنوان ترحيبي/شاشة افتتاحية، الرقم الأبرز | `displayLarge` · `displayMedium` · `displaySmall` |
| `stat` | 24 | w800 | 1.15 | أرقام الإحصاءات والجداول (أرقام tabular) | — (استخدم `RaqimType.stat`) |
| `h1` | 26 | w800 | 1.3 | عنوان الصفحة الرئيسي | `headlineLarge` |
| `h2` | 22 | w800 | 1.35 | عنوان قسم كبير | `headlineMedium` · `titleLarge` |
| `h3` | 19 | w800 | 1.4 | عنوان بطاقة أو قسم فرعي | `headlineSmall` |
| `title` | 17 | w800 | 1.45 | عنوان عنصر/صف/نافذة | `titleMedium` |
| `bodyLg` | 16 | w600 | 1.55 | نص تمهيدي أو فقرة بارزة | `bodyLarge` |
| `body` | 15 | w600 | 1.6 | النص الأساسي | `bodyMedium` (و`titleSmall` بوزن w700) |
| `button` | 15 | w800 | 1.2 | نص الزر الأساسي | `labelLarge` |
| `bodySm` | 13 | w600 | 1.55 | نص ثانوي ووصف | `bodySmall` (بلون `ink2`) |
| `buttonSm` | 13 | w800 | 1.2 | أزرار صغيرة وشرائح | `labelMedium` |
| `label` | 12 | w700 | 1.4 | تسمية حقل أو شارة | — (استخدم `RaqimType.label`) |
| `caption` | 11 | w700 | 1.4 | تعليق أو تلميح | `labelSmall` (بلون `ink2`) |
| `micro` | 10 | w700 | 1.35 | أصغر نص مسموح (عدّاد/شارة دقيقة) | — (استخدم `RaqimType.micro`) |

**أحجام الأيقونات الثابتة:** `iconSm = 18` · `iconMd = 20` · `iconLg = 24` · `iconXl = 28`.
**ألوان `textTheme({ink, ink2})`:** `ink` لكل النصوص، و`ink2` لـ `bodySmall` و`labelSmall` فقط.
**`stat` وحده** يحمل `FontFeature.tabularFigures()` (عبر `RaqimType.tabularFigures`)؛ استخدمه لكل رقم في جدول أو مال.

---

## 3) قواعد الحاويات

- **النص المتدفق (الفقرات):** الحاوية تنمو مع النص — استخدم `minHeight` أو اتركها بلا ارتفاع، **ولا تستخدم `height` ثابتًا** أبدًا لأي عنصر يحتوي نصًا يمكن أن يلتف.
- **العناصر أحادية السطر الثابتة** (الشرائح chips، الشارات badges، التبويبات tabs، الأزرار المضغوطة): `maxLines: 1` + `softWrap: false` + `FittedBox(fit: BoxFit.scaleDown)` حتى يمتص العنصر تكبير النظام دون أن يفيض.
- **الفقرات تلتف وتكبر حاوياتها** — **ويُمنع `FittedBox` على فقرة كاملة** (يصغّر النص تحت الحد المقروء).
- **`FittedBox(scaleDown)` للعناصر المختصرة فقط** (سطر واحد، زر، شارة رقمية) لا للنصوص الطويلة.
- **الأرقام والجداول:** أرقام `tabular` + عزل اتجاه LTR للأرقام داخل واجهة RTL (`textDirection: TextDirection.ltr` على `Text` الرقمي أو `Directionality`)، حتى لا تنقلب الفواصل والرموز.
- **ممنوع حساب حجم النص من مقياس النظام:** لا `MediaQuery.textScaleFactorOf(context)` ولا `textScaleFactor` في أي عملية ضرب. الحصر يتم مرة واحدة في `app.dart`.
- **ممنوع `TextScaler` يدوي في الشاشات**؛ اترك النص يرث الحصر من جذر التطبيق.

---

## 4) قواعد عبر الأجهزة

| الفئة | العرض | نمط التنقل (`AppBreakpoints`) |
|---|---|---|
| هاتف (compact) | 320–599dp (المستهدف 320–430dp) | شريط سفلي |
| جهاز لوحي (rail) | 600–1023dp (`railMin = 600`) | شريط جانبي مدمج |
| سطح مكتب (expanded) | ≥ 1024dp (`expandedMin = 1024`) | شريط جانبي موسّع (كامل عند ≥ 1200) |

- **أقصى عرض للمحتوى:** `AppBreakpoints.maxContentWidth = 1200` (النماذج `formWidth = 640`، القوائم القرائية `readingWidth = 800`، الجداول تحتاج ≥ `tablesMinWidth = 720` مع `tabletShortestSide = 600`).
- **الأحجام لا تتغير مع الفئة**؛ الذي يتغير هو الشبكة والأعمدة والمسافات فقط.
- **مصفوفة الاختبار الدنيا لكل شاشة:** عرض `320` و`360` و`412` مع مقياس نص `1.0` و`1.3` (و`0.9` للتأكد من عدم الانكسار عند التصغير).
- اختبر أيضًا ارتفاعًا قصيرًا (`denseHeight = 500`) للتأكد من عدم تجاوز القوائم للنافذة.

---

## 5) أمثلة كود

```dart
// ✅ صحيح: حجم ثابت من الرموز
Text('إجمالي الحضور', style: RaqimType.styleOf(RaqimType.h3, color: ink));

// ✅ صحيح: عبر TextTheme الموحّد (يُبنى من RaqimType.textTheme)
final t = Theme.of(context).textTheme;
Text('اسم الطالب', style: t.titleMedium);

// ❌ خاطئ: حجم مشتق من عرض الشاشة
fontSize: MediaQuery.sizeOf(context).width * 0.045,

// ❌ خاطئ: حساب يدوي على مقياس النظام
fontSize: 15 * MediaQuery.textScaleFactorOf(context),
```

```dart
// ✅ صحيح: زر/شارة أحادية السطر تمتص التكبير
SizedBox(
  height: 44,
  child: FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      'تسجيل الحضور',
      maxLines: 1,
      softWrap: false,
      style: RaqimType.styleOf(RaqimType.button, color: onGreen),
    ),
  ),
)

// ✅ صحيح: فقرة داخل حاوية تنمو (min-height لا height)
ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 56),
  child: Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      'نص توضيحي قد يلتف على أكثر من سطر حسب عرض الجهاز.',
      style: RaqimType.styleOf(RaqimType.body, color: ink),
    ),
  ),
)

// ✅ صحيح: رقم إحصائي بأرقام ثابتة العرض ومعزول LTR
Text(
  '1,240',
  textDirection: TextDirection.ltr,
  style: RaqimType.styleOf(RaqimType.stat, color: ink),
)

// ❌ خاطئ: FittedBox على فقرة كاملة أو ارتفاع ثابت لنص متدفق
SizedBox(height: 44, child: FittedBox(child: Text(paragraph)))
```

**كيف تقرأ `Theme.of(context).textTheme`؟** الجدول في القسم (2) هو الخريطة نفسها: `displayLarge` = 34 · `headlineLarge` = 26 · `headlineMedium`/`titleLarge` = 22 · `headlineSmall` = 19 · `titleMedium` = 17 · `bodyLarge` = 16 · `bodyMedium` = 15 · `bodySmall` = 13 (بلون `ink2`) · `labelLarge` = 15 w800 · `labelMedium` = 13 w800 · `labelSmall` = 11 (بلون `ink2`). وما ليس له مقابل Material (`stat`, `label`, `micro`, `display` بوزن 800) يُستدعى مباشرة عبر `RaqimType.styleOf`.

---

## 6) التحقق الآلي

```bash
cd raqim
flutter test test/raqim_type_test.dart
```

يفحص الاختبار: مطابقة كل رمز في `RaqimType.all` لجدول هذا الملف (الحجم/الوزن/الارتفاع)، تفرّد الأسماء، بقاء الأحجام في `10..34` والارتفاعات في `1.0..1.7` والأوزان في `w600/w700/w800`، حصر `clampScaler` عند `0.5→0.9` و`3.0→1.3`، خريطة `textTheme` وألوانها، وحصر مقياس `2.5` إلى `13.0` داخل شجرة الويدجت.

```bash
cd raqim
dart analyze lib/app.dart test/raqim_type_test.dart
```

عند إضافة رمز جديد أو تعديل حجم: عدّل `raqim_type.dart` **و** جدول القسم (2) هنا **و** `_approved` في الاختبار معًا، وإلا يفشل الاختبار (وهذا مقصود).
