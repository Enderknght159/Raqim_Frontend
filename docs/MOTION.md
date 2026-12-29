# الحركة في التطبيق — «حركة ز»

> **المرجع البرمجي:** `lib/core/theme/raqim_motion.dart` (`RaqimMotion`).
> **الاختبارات:** `test/raqim_motion_test.dart`، `test/raqim_motion_kit_test.dart`، `test/raqim_page_transitions_test.dart`، `test/raqim_route_duration_test.dart`.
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
- ضغط العناصر: إزاحة 2px أو تغيّر لون/طبقة فقط — لا تُضاف ظلال عند الضغط.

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
| `DistributionBars` | نمو بالأعمدة من الأسفل 780 `soft` + 100 (مع `stagger` لكل عمود) | ارتفاع كامل فورًا |
| `AttendanceTrendChart` / `Sparkline` | رسم المسار 900 `out` + 160 عبر `PathMetrics` | المسار كاملًا فورًا |
| `IconToggleGroup` / `RatingBar` | `t2` (200ms) | `Container` عادي بلا Controller |
| الشخصية (نقر/فقاعة) | نقزة 820 `spring` + فقاعة 450 (`charPop`، شفافية 180ms) تبقى 1500ms ثم تختفي؛ عبارات `kRaqimCharPhrases` | بلا حركة |
| `RaqimConfetti` | ≤1400ms `CustomPainter` واحد ثم يزيل نفسه | لا يفعل شيئًا |
| انتقالات الصفحات | push 500ms `soft` (عكسي `inCurve`)؛ تبويب 380ms `soft` (13 جذر دوك)؛ `RaqimTabEntrance` 380ms | الطفل مباشرة بلا animation |

- `AnimatedEntrance` و`Skeleton` و`AppLoading` و`ConnectivityBanner` مبنية على قاعدة `reduced`.
- الاختبارات الحارسة: `cd raqim && flutter test test/raqim_motion_test.dart test/raqim_motion_kit_test.dart test/raqim_page_transitions_test.dart test/raqim_route_duration_test.dart`.
