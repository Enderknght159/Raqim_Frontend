# الحركة في التطبيق — «حركة ز»

> **المرجع البرمجي:** `lib/core/theme/raqim_motion.dart` (`RaqimMotion`).
> **الاختبارات:** `test/raqim_motion_test.dart`، `test/raqim_motion_kit_test.dart`، `test/raqim_page_transitions_test.dart`، `test/raqim_route_duration_test.dart`، إضافة إلى اختبارات Element Motion الجديدة: `test/raqim_toast_test.dart`، `test/raqim_button_chip_motion_test.dart`، `test/raqim_list_row_stat_tile_motion_test.dart`، `test/raqim_banner_skeleton_motion_test.dart`، `test/raqim_empty_state_motion_test.dart`، `test/raqim_quran_attendance_stars_motion_test.dart`، `test/raqim_charts_confetti_splash_motion_test.dart`.
> **التوست:** `lib/core/widgets/raqim_toast.dart` (`RaqimToast.show` / `RaqimToast.dismiss`) — بديل `SnackBar` في كل التطبيق.
> مرجع التصميم: خطة الحركة التفاعلية `ui-lab/haraka.html` + `ui-lab/tajriba-motion.js` في مجلد المشروع.
> **تحديث الجولة 8 (قرار المالك 2026-12-28):** «5 مدد فقط» لم يعد صحيحًا — أُضيفت ثوابت المدد الحرفية المسمّاة من البروتوتايب، وعاد **الظل الخفيف** كجزء من الهوية عبر رموز `RaqimShadows` فقط (بديلًا عن قاعدة «لا ظلال» السابقة).

## 1) المدد الأساسية العامة

| الرمز | المدة | الاستخدام النموذجي |
|---|---:|---|
| `t1` | 120ms | ضغط زر، تبديل حالة صغيرة، ظهور حدّ |
| `t2` | 200ms | تبديل تبويب/شريحة، إغلاق قائمة |
| `t3` | 320ms | ظهور بطاقة/صف، انتقال حالة، تغيّر قيمة شريط تقدّم |
| `t4` | 480ms | فتح/إغلاق ورقة سفلية، دخول شاشة |
| `t5` | 720ms | حركة البطل (cover) أو الشخصية في شاشات الترحيب فقط |

```dart
AnimatedContainer(
  duration: RaqimMotion.duration(context, RaqimMotion.t2),
  curve: RaqimMotion.soft,
  ...
);
```

> `t1..t5` عامة للتفاعلات العادية؛ الأجزاء التي تنقل حركة البروتوتايب حرفيًا تستخدم الثوابت المسمّاة في §3 (لا تُستبدل بـ `t1..t5`).

## 2) المنحنيات والنوابض

| الرمز | القيمة | المعنى |
|---|---|---|
| `out` | `Cubic(0.22, 1, 0.36, 1)` | خروج/دخول قياسي سريع البداية |
| `soft` | `Cubic(0.32, 1.25, 0.5, 1)` | الأوراق والغطاء (sheet/cover) |
| `inCurve` | `Cubic(0.5, 0, 0.75, 0)` | خروج متسارع |
| `spring` | `Cubic(0.34, 1.56, 0.64, 1)` | تجاوز خفيف للشارات/العلامة |
| `snap` | `Cubic(0.2, 0, 0, 1)` | ضغط/انبثاق |

| النابض | الصلابة | التخميد | الاستخدام |
|---|---:|---:|---|
| `snapSpring` | 600 | 38 | لقطات التنقّل السريعة |
| `popSpring` | 420 | 26 | فتح القوائم/Chips |
| `settleSpring` | 260 | 28 | استقرار الأوراق واللوحات |
| `hopSpring` | 340 | 20 | قفزة الشخصية/الأيقونة |

محدّدات الارتداد المعتمدة في التصميم: **4.5%** لعناصر الواجهة، **10%** للبطل، **13%** للشخصية. لا تتجاوزها الحركات المنفذة في Flutter.

## 3) ثوابت المدد المسمّاة (حرفية من البروتوتايب — `RaqimMotion`)

| الرمز | القيمة | المستخدم / المعنى |
|---|---:|---|
| `revealOpacity` | 500ms | `RaqimReveal`: تلاشي الظهور (`out`) |
| `revealMove` | 580ms | `RaqimReveal`: تحويل `translateY(16) scale(.988)` (`soft`) |
| `stagger` | 42ms | خطوة التأخير المتتابع: `min(index,5) * 42` |
| `tab` | 380ms | انتقال التبويب (`RaqimTabTransitionsBuilder`, `RaqimTabEntrance`) |
| `page` | 500ms | انتقال push/pop (`RaqimPageTransitionsBuilder`) |
| `countUp` | 900ms | العدّاد (`easeOutCubic`) |
| `grow` | 780ms | نمو الأشرطة (`soft`) |
| `growDelay` | 100ms | تأخير بدء النمو (وأساس `grow + index*30ms`) |
| `ring` | 950ms | مسح الحلقة الدائرية (`out`) |
| `ringDelay` | 120ms | تأخير بدء مسح الحلقة |
| `draw` | 900ms | رسم مسار/خط (`out`) |
| `drawDelay` | 160ms | تأخير بدء الرسم |
| `fadePop` | 450ms | `RaqimFadePop`: ظهور صغير (pop) بمنحنى `spring` |
| `shake` | 420ms | `RaqimShake`: اهتزاز التحقق (`0,-6,5,-4,3,0`) |
| `shakeStep` | 60ms | خطوة زمنية داخل الاهتزاز متعدد الخطوات |
| `sheetIn` | 560ms | دخول الورقة السفلية (`soft`) |
| `sheetOut` | 280ms | خروج الورقة السفلية (`inCurve`) |
| `backdropIn` | 300ms | تلاشي الخلفية المعتمة خلف الأوراق/الحوارات |
| `dialogIn` | 460ms | دخول الحوار (scale .86→1، `spring`) |
| `dialogFade` | 220ms | تلاشي الحوار/الحاجز |
| `appBarSolid` | 280ms | انتقال الشريط العلوي إلى `is-solid` |
| `press` | 90ms | استجابة الضغط (إزاحة/تكبير) |
| `pressColor` | 120ms | استجابة الضغط (تلاشي لون/طبقة) |
| `hop` | 820ms | نقزة الشخصية (`charHop`، `spring`) |
| `charPop` | 450ms | ظهور فقاعة الشخصية (شفافيتها 180ms) |
| `sheetDragClose` | 1500ms | إغلاق/سحب الورقة الطويل + مدة بقاء فقاعة الشخصية 1500ms |
| `scan` | 2200ms | دورة خط مسح الباركود/QR (ذهاب وعودة) |

ثوابت إضافية داخل مكوّناتها:
- `RaqimSlidingTabs.indicatorMove = 460ms` (`spring`) · `indicatorWidth = 420ms` (`soft`).
- `kRaqimGrowStaggerStep = 30ms` (`RaqimGrow`/`ProgressBar`: `growDelay + index.clamp(0,8) * 30ms`).
- خطوات الاهتزاز: `shakeStep = 60ms` × مراحل المفاتيح ضمن 420ms.

## 4) قواعد التكوين البصري

- الورقة السفلية تتحرك بمعامل **1×**، خلفية الشاشة الخضراء **0.40×**، غطاء الرأس (cover) **0.16×** مع تلاشٍ إلى **82%** عندما تنزلق الورقة فوقه (إطار `RaqimCoverScaffold`).
- الدوك والزر العائم يدخلان مرة واحدة (`dockIn` 620ms، `fabIn` 600ms + تأخير 120ms) ويختفيان عند النزول بالتمرير (الدوك `118%` 480ms + opacity 280ms؛ FAB `146px` 460ms + opacity 260ms). الدوك داخل شريط `Scaffold` لتفادي قفزات التمرير.
- **الظل الخفيف (قرار الجولة 8):** ظل مسطّح خفيف من `RaqimShadows` فقط (`card`, `stat`, `ticket`, `sheet`, `dock`, `dockOn`, `cta`, `ctaSm`, `sticker`, `bell`, `wordmark`, `dot`) على الأسطح المعتمدة. **ممنوع** `BoxShadow` يدوي، **ممنوع** التوهّج/الهالة (الزر العائم `RaqimFab` يبقى بلا ظل/هالة)، وممنوع `BackdropFilter`/التدرجات.
- ضغط العناصر: لا تُضاف ظلال عند الضغط. `AppButton`: ضغط `scale(.955) + translateY(1px)` خلال 70ms (`RaqimMotion.snap`) ثم ارتداد `spring` خلال 320ms (`t3`)؛ `AppButton.danger`: مستوٍ 90ms (`press`) بلا تكبير/ارتداد؛ مؤشر التحميل: دورة 0.8s خطية. (قاعدة «إزاحة 2px فقط» القديمة لم تعد صحيحة.)

## 5) تقليل الحركة (Reduced Motion) والوضع المحيط (Ambient)

النظام قد يطلب إيقاف الحركة (`MediaQuery.disableAnimations` أو `accessibleNavigation`). كل حركة يجب أن تمرّ عبر:

```dart
if (RaqimMotion.reduced(context)) {
  return child; // بدون Controller أو Ticker
}
final d = RaqimMotion.duration(context, RaqimMotion.t4); // Duration.zero عند التقليل
```

**قاعدتان منفصلتان في `RaqimMotion`:**
- `RaqimMotion.reduced(context)` → `true` عند `disableAnimations || accessibleNavigation`. تُستخدم لكل الحركات (بما فيها الاستجابة لمرة واحدة). `RaqimMotion.duration(context, base)` ترجع `Duration.zero` عندها.
- `RaqimMotion.ambient(context)` → `true` فقط إذا لم يكن `reduced` **و** التطبيق ليس تحت اختبار (`flutter test`/`integration_test`، يُكتشف وقت التشغيل عبر `TestPlatformDispatcher` + `isFlutterTest` const) **أو** كان `RaqimMotion.debugAmbientInTests = true` (اختبار يريد فحص المسار المحيط؛ يُعاد إلى `false` في `addTearDown`، ولا يُضبط في كود الإنتاج). `reduced` تغلب دائمًا على `debugAmbientInTests`.
- **الحلقات الزخرفية** (طفو/ميل الشخصية، مسح `RaqimScanLine`، نبضات الخمول) تشترط `ambient(context)`؛ **ردود الفعل لمرة واحدة** (Reveal/CountUp/Grow/FadePop/Shake/الأوراق/الحوارات/الحلقة/الرسم) تشترط `reduced` فقط.
- لا حلقات زخرفية على مسار التمرير؛ وكل `Ticker` يتوقف عند اكتمال الحركة ويُحرَّر في `dispose`.

### سلوك المكوّنات تحت `reduced` / `ambient`
| المكوّن | عادي | reduced |
|---|---|---|
| `RaqimReveal` | opacity 500 + move 580 + stagger 42×min(index,5) | يظهر فورًا بلا ticker |
| `RaqimCountUp` | 900ms `easeOutCubic` من 0؛ `countOnce: false` يعيد العدّ لكل تغيّر، و`countOnce: true` يعدّ مرة ثم تُثبَّت القيم اللاحقة فورًا | القيمة النهائية فورًا |
| `RaqimGrow` | 780ms `soft` بعد `growDelay + index*30ms` | `scaleX = value` فورًا |
| `RaqimFadePop` | 450ms `spring`: opacity 0→1 + scale .9→1 + translateY 8→0 | الإطار النهائي بلا ticker |
| `RaqimShake` | 420ms عند تغيّر `trigger` بمفاتيح `0,-6,5,-4,3,0` | يُتخطّى بلا Controller |
| `RaqimSlidingTabs` | مؤشر 460ms `spring` + عرض 420ms `soft` | `Duration.zero` |
| `RaqimScanLine` | مسح 2200ms ذهابًا وعودة بشرط `active && ambient` | خط ثابت في المنتصف بلا ticker |
| `showRaqimSheet` | slide 106%→0 بـ 560 `soft`؛ خروج 280 `inCurve`؛ حاجز 300 | مدة صفر |
| `showRaqimDialog` | scale .86→1 بـ 460 `spring` + تلاشي 220 (عكسي 220) | فوري |
| `ProgressBar` / `SplitProgressBar` | نمو 780 `soft` + تأخير متتابع 30ms؛ تغيّر القيمة يتلاشى عبر `t3` | القيمة النهائية فورًا |
| `PercentDonut` / `AttendanceDonut` / `AttendanceRing` | مسح 950 `out` + تأخير 120 | يرسم النهائي بلا ticker |
| `DistributionBars` | نمو الأعمدة من الأسفل بـ `scaleY` 600ms `soft` + تباعد 50ms لكل عمود (مع تأخير بدء 100ms من `RaqimMotion.growDelay` — متبقٍّ للتوافق مع `raqim_motion_kit_test.dart`) | ارتفاع كامل فورًا |
| `AttendanceTrendChart` / `Sparkline` | رسم المسار 900 `out` + 160 عبر `PathMetrics` | المسار كاملًا فورًا |
| `IconToggleGroup` / `RatingBar` | `t2` (200ms) | `Container` عادي بلا Controller |
| الشخصية (نقر/فقاعة) | نقزة 820 `spring` + فقاعة 450 (`charPop`، شفافية 180ms) تبقى 1500ms ثم تختفي؛ عبارات `kRaqimCharPhrases` | بلا حركة |
| `RaqimConfetti` | 750ms `CustomPainter` واحد (26 قصاصة) ثم يزيل نفسه | لا يفعل شيئًا |
| انتقالات الصفحات | push 500ms `soft` (عكسي `inCurve`)؛ تبويب 380ms `soft` (13 جذر دوك)؛ `RaqimTabEntrance` 380ms | الطفل مباشرة بلا animation |

- `AnimatedEntrance` و`AppLoading` و`ConnectivityBanner` مبنية على قاعدة `reduced`؛ `Skeleton` يظهر ثابتًا تحت `reduced` ونبضه (`opacity 1 ↔ .45`) زخرفي مشروط بـ `ambient`.
- الاختبارات الحارسة: `cd raqim && flutter test test/raqim_motion_test.dart test/raqim_motion_kit_test.dart test/raqim_page_transitions_test.dart test/raqim_route_duration_test.dart test/raqim_toast_test.dart test/raqim_button_chip_motion_test.dart test/raqim_list_row_stat_tile_motion_test.dart test/raqim_banner_skeleton_motion_test.dart test/raqim_empty_state_motion_test.dart test/raqim_quran_attendance_stars_motion_test.dart test/raqim_charts_confetti_splash_motion_test.dart`.

## 6) تطبيق العناصر (Element Motion — Haraka)

المواصفات المنفّذة فعليًا في `lib/` (كلها تحترم `RaqimMotion.reduced`، والحلقات الزخرفية مشروطة بـ `ambient`):

| المكوّن | المواصفة المنفّذة |
|---|---|
| `AppButton` | ضغط `scale(.955) + translateY(1px)` خلال 70ms (`snap`) ثم ارتداد `spring` 320ms (`t3`)؛ `danger`: مستوٍ 90ms (`press`) بلا تكبير/ارتداد؛ مؤشر التحميل يدور 0.8s خطيًا؛ بلا ظل عند الضغط. |
| `AppChip` | ارتداد `spring` 340ms على الإفلات (ضغط `scale(.93)`)؛ دخول `scale(.82→1)` خلال 300ms `spring`. |
| `ListRow` | دخول `opacity 0→1` + `translateX(14px→0)` خلال 520ms `soft` بتأخير `min(index,5) × 45ms` (سقف 6 صفوف = 225ms)؛ `index` اختياري (افتراضي 0 = بلا تأخير)؛ ضغط `scale(.98)` وارتداد 320ms `spring`. |
| `StatTile` | عدّاد تصاعدي 900ms `easeOutCubic` يحافظ على تنسيق القيمة (فواصل/نسبة)؛ ضغط `scale(.97)` وارتداد 320ms `spring`؛ نبض تحديث القيمة `scale(1.03)` بلا إعادة عدّ كاملة. |
| `InfoBanner` | دخول `opacity 0→1` + `translateY(-10px→0)` + `scale(.97→1)` خلال 500ms `soft`؛ نبض أيقونة واحد `1.08×` عند أول ظهور فقط. |
| `Skeleton` | نبض `opacity 1 ↔ .45` بدورة 1.4s `ease-in-out` بلون واحد (`AppColors.line2`) بلا تدرّج ولا lerp، ومشروط بـ `ambient` (يتوقف تحت `reduced`). |
| `EmptyState` | ظهور pop 420ms `spring` (`scale .82→1`)؛ طفو/تمايل محيطي (طفو ±7px/3.8s + ميل ±2°/6.5s) مشروط بـ `ambient`؛ نقرة الرسم: قفزة squash 720ms `spring`؛ زر الإجراء `AppButton`. |
| `RaqimToast` | `Overlay` مباشرةً (بلا `ScaffoldMessenger`/`SnackBar`)، واحد في كل مرة (الجديد يُزيل السابق)؛ دخول `translateY(18px) + scale(.92→1)` خلال 480ms `spring` وتلاشٍ 200ms؛ بقاء 3.2s (يتوقف عند مرور المؤشر)؛ خروج بتلاشٍ 200ms؛ إجراء واحد كحد أقصى؛ تحت `reduced` يظهر فورًا. **الترحيل:** 76 موضع نداء في 37 ملفًا تحوّلت إلى `RaqimToast.show`؛ `showSnackBar` في `lib/` = 0. |
| `QuranGrid` (`PageGridCell`) | دخول متتابع 22ms (سقف index 12) مع `scale(.7→1)` + `translateY(8→0)` + opacity خلال 380ms `spring`؛ نبض النقر 1.15× خلال 460ms؛ شريط البطارية 440ms `out`؛ تحت `reduced` الإطار النهائي بلا ticker. |
| `AttendanceStatusChip` | عند تغيّر الفئة/العدد: نبض الأيقونة 1.12× مع ميل −5° ونبض العدّاد 1.2× خلال 460ms (`hd-pop` spring)؛ تحت `reduced` بلا Transform. |
| `RatingStars` | نبض تسلسلي للنجوم الممتلئة فقط بذروة 1.3× وتباعد 90ms (360ms صعود + 360ms هبوط)؛ يُعاد عند التقييم أو تغيّره؛ تحت `reduced` بلا controller. |
| `DistributionBars` | أعمدة `scaleY` من الأسفل 600ms `soft` + تباعد 50ms (مع تأخير بدء 100ms من `RaqimMotion.growDelay` — متبقٍّ للتوافق مع `raqim_motion_kit_test.dart` وليس في CSS البروتوتايب)؛ تحت `reduced` ارتفاع كامل فورًا. |
| `RaqimConfetti` | انطلاق 750ms (26 قصاصة، `CustomPainter` واحد) ثم يزيل نفسه؛ تحت `reduced` لا يفعل شيئًا. |
| `SplashScreen` | دخول الشاشة: تلاشٍ + `scale(.96→1)` خلال 500ms `out`؛ `splashPop` للشعار/الشخصية/العنوان/العنوان الفرعي/التذييل (0/120/250/350/450ms)؛ الفقاعات ونبض النقاط زخرفية مشروطة بـ `ambient`/`debugAmbientLoopsInTests` وتتوقف تحت `reduced`. |

> سلامة الحركة: ما سبق يحترم `reduced` و`ambient`، وتغطيه 7 ملفات اختبار جديدة + الاختبارات الحارسة المحدّثة (`raqim_controls_test`، `raqim_shadow_squircle_rules_test`، `widget_test`). آخر تحقق: `flutter analyze --no-pub` نظيف و`flutter test --no-pub` → 1370 اختبارًا ناجحًا.

### المتبقي الاختياري (P2)

- ترحيل `Icons.*` المباشرة إلى `RaqimIcons` (نحو 710 استخدامات في 104 ملفات) — لم يُنفَّذ.
- رموز `RaqimShadows` غير المستخدمة (7): `ticket`، `fab`، `ctaSm`، `sticker`، `bell`، `wordmark`، `dot` — لم تُحذف.
- `DistributionBars`: حدّ أقصى لعدد الأعمدة (bar cap) في `metric_charts` — لم يُضف.
- `AdminPeopleSwitcher` و`_LevelSegment`: لم تُراجع حركتهما في هذه الجولة.
- عناصر التحكم `Switch`/`Checkbox`/`Radio`: جرد 22 موضعًا في 14 ملفًا (Material: `Switch` 2، `SwitchListTile` 7، `Checkbox` 6، `CheckboxListTile` 7، `Radio` 0، adaptive/Cupertino 0). مؤجّلة إلى P2 بانتظار مجموعة عناصر مشتركة مهيَّأة (`RaqimSwitch`/`RaqimCheckbox`/`RaqimRadio`) تدعم `RaqimMotion`/`reduced`؛ **لم تُعدَّل** (السمة الحالية في `app_theme.dart` فقط، و`_OnlineSwitch` مخصّص أصلًا).
- إزالة تأخير 100ms المبدئي في `DistributionBars` (للتوافق مع `raqim_motion_kit_test.dart`) تتطلب تحديث ذلك الاختبار.
