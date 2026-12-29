# نظام الغلاف والخبرة — مطابقة البروتوتايب 100%

> المرجع البصري الحرفي: `ui-lab/tajriba.css` + `ui-lab/tajriba.js` + `ui-lab/tajriba-motion.js` + `ui-lab/hawiya.css` (المتغيرات).
> مرجع الحركة: `docs/MOTION.md`. مرجع الخطوط: `docs/TYPOGRAPHY.md`. التباين: `docs/CONTRAST.md`.

## 0) قرارات المستخدم الملزمة (محادثة 2026-12-28)

1. **تأثيرات الخلفية مستثناة من قاعدة «لا شفافية»**: `rgba` مسموح داخل `.pa-bg` (الدوائر b1..b5) ونصوص الغلاف البيضاء شبه الشفافة كما في البروتوتايب.
2. **الأخضر الفاقع `#00A572` (`AppColors.brand`) هو خلفية الغلاف** كما في البروتوتايب، مع النصوص البيضاء الكبيرة (والشرائح الصغيرة كما في البروتوتايب). `greenDeep` يبقى للنصوص الصغيرة على الأخضر خارج الغلاف (أزرار، شارات، صفوف).
3. **لا هالة للزر العائم** (`.fab-halo` / `fabHalo` غير منقولين). الزر العائم 54px دائري squircle فقط.
4. **مطابقة 100% للبروتوتايب**: كل الأغلفة (46 غلافًا في 43 شاشة) والخلفيات وأنماط bg والشخصيات والحركات.
5. الشاشات الكبيرة (الإدارة) تُرحَّل بالتوازي كغيرها.
6. **النص أولى من الحذف**: إذا أمكن التوفيق بين نص البروتوتايب والمنطق نُفِّذ النص؛ الحذف فقط عند تعذر المنطق النهائي.

### قرارات الجولة 8 (2026-12-28 — تجاوز المالك)

7. **الظل الخفيف يعود للهوية**: `RaqimShadows` (`lib/core/theme/raqim_shadows.dart`) هو تحويل حرفي لـ `../ui-lab/calm.css` `[data-sh="soft"]` (`--sh-card` … `--sh-dot`). **إلزامي** على البطاقات والصفوف والإحصاءات والأوراق والدوك + العنصر النشط فيه وزر CTA الأساسي (والتذكرة/الملصق/الجرس/الشعار/النقطة حيث وُجدت). **يُمنع** أي `BoxShadow` مكتوب يدويًا؛ **يُمنع** التوهّج (`glow`/`halo`) و`BackdropFilter` والتدرجات. **الزر العائم يبقى مسطّحًا بلا هالة** (`RaqimShadows.fab` غير مطبَّق على `RaqimFab`). الحدود/الخطوط الشعرية تبقى كما هي.
8. **الـ squircle الأصلي إلزامي**: الشكل `RoundedSuperellipseBorder` عبر `RaqimRadii.squircle(r)` / `squircleTop(r)` بمقياس الهوية `r1..r8`:
   `r1 16.8` شرائح/شارات/عدّادات/أيقونات داخلية · `r2 22.4` أزرار صغيرة/حقول مصغّرة · `r3 25.2` حقول وأزرار أساسية · `r4 28` بلاطات أيقونات/بطاقات إحصاء · `r5 33.6` صفوف/بطاقات/ملاحظات · `r6 36.4` بطاقات دورات/تذاكر · `r7 39.2` دوك/قوائم/حوارات/ورقات منبثقة · `r8 56` **أعلى الورقة السفلية فقط** (`squircleTop(r8)`).
   الاستثناء الموثَّق: حقول الإدخال تبقى `OutlineInputBorder` (لا يقبل `RoundedSuperellipseBorder`) بنصف قطر `r3`. المقياس القديم `xs..hero` ممنوع في `lib` (يبقى aliases توافق فقط داخل `raqim_radii.dart`) ولا يُستخدم للأسطح الجديدة؛ `pill`/الكبسولات/الحبوب معفاة (وكذلك أطراف أشرطة `progress_bar`/`raqim_fab`/`raqim_scan_line`/`metric_charts`).
9. **سياسة مقاس الغلاف الجديدة**: ارتفاع الغلاف `even(round(oldBase × 1.185))` محصورًا **[260, 324]** (الترحيب 560، الكشك 0)؛ الشخصيات +20% (سقف 148 للمحتوى و182 للترحيب)؛ محتوى الغلاف = **العنوان + سطر meta واحد فقط** (يُزال kicker/الشارة/الرقائق/المقاييس من الأغلفة الجديدة؛ المكوّنات تبقى في المكتبة).
10. **تبديل الوضع والأدوار**: `AppMode { student, supervisor, teacher }` بعلامات `الطالب / المشرف / المدرس`، `ModeSwitcher` فعّال في شريط الشاشات الجذرية، حرّاس `surfaceRedirect` و`landingPathForActiveMode`، وعزل قدرات المعلم عن واجهة الإدارة (`capabilitiesForMode(teacher: false)`، `activeModeOf`، `capability isolation`).
11. **الالتزام الحركي الكامل**: كل الشاشات تستخدم ثوابت `RaqimMotion` المسمّاة ومكوّنات `RaqimFadePop`/`RaqimShake`/`RaqimSlidingTabs`/`RaqimScanLine`/`showRaqimSheet`/`showRaqimDialog`، وتُحترم `reduced` و`ambient` (انظر `docs/MOTION.md`).
12. **قائمة استثناءات فرض الهوية (نهائية بعد تدقيق الهوية P0/P1)** — ما عداها مخالفة:
    - **`Color(0x...)` الخام** مسموح فقط في: ملفات رموز الثيم (`app_colors`، `app_theme`، `raqim_shadows`، `raqim_contrast`، `raqim_radii`، `raqim_type`)، ولوحة الكشك `lib/features/admin/presentation/screens/kiosk_palette.dart` (رموز صلبة مسبقة المزج موثّقة المصدر)، وملفات نظام الغلاف (`raqim_backdrop`، `raqim_cover`، `raqim_cover_scaffold`، `raqim_cover_character`، `mode_switcher`)، واستثناء شفافية الأبيض في الإقلاع `splash_screen.dart`، ومولّد PDF الباركود `barcode_pdf_builder.dart` (PDF فقط).
    - **`Colors.*` الخام** ممنوع في ودجات الميزات إلا `Colors.transparent` المحايد؛ المحتوى الأبيض على الأسطح الصلبة عبر `RaqimSurface.*.on` (`fill`/`on`)، والأسطح عبر `AppColors.*`/الرموز المسمّاة. `Colors.*` الخام يبقى محصورًا في ملفات الثيم/الغلاف/الإقلاع.
    - **`withValues(alpha:)`/`withOpacity(`** مسموح فقط في: حواجز `adaptive_sheet`، وملفات الغلاف/الخلفية/الإطار (`raqim_backdrop`، `raqim_cover`، `raqim_cover_scaffold`)، والإقلاع `splash_screen.dart`، ورسّامي المخططات/الخطوط الشرارية/الكونفيتي (`metric_charts`، `sparkline`، `raqim_confetti`)؛ وكل شفافية في الميزات/الأنماط استُبدلت بلون صلب/رمز مسمّى (وللكشك رموز `KioskPalette` الصلبة مسبقة المزج).
    - **`TextStyle(` الخام** مسموح فقط في `raqim_type.dart` ومولّد PDF؛ و**`fontSize:` الخام** ممنوع إلا استثناء `PointsValue` القديم/PDF (انظر `docs/TYPOGRAPHY.md`).
    - **أسماء أنصاف الأقطار القديمة `xs..hero`** ممنوعة في `lib` (تبقى aliases توافق فقط داخل `raqim_radii.dart`)؛ الأسطح تستخدم `r1..r8`؛ `AdaptiveSheet` حواره `r7` (39.2) وورقته السفلية `squircleTop(r8)` (56)؛ حقول الإدخال تحتفظ باستثناء `OutlineInputBorder` الموثّق؛ والكبسولات/الحبوب/أطراف الأشرطة (`progress_bar`، `raqim_fab`، `raqim_scan_line`، وغطاء شريط `metric_charts`) معفاة.
    - **البطاقات العلوية المكتوبة يدويًا** تحمل الآن `RaqimShadows.card`: `_HubCard` (admin_system)، `_RequestCard` (change_requests)، بطاقات طابور واتساب الثلاث (`_ProgressCard`/`_QueueCard`/`_DoneRecipientsCard`)، `_paperCard` (quran)، `_PaCard`/`_QueueRow` (الكشك)، `_identityCard` (login)؛ اللوحات/البلاطات الداخلية تبقى مسطّحة، والـ FAB يبقى مسطّحًا.
    - **رموز `AppColors` الدلالية الجديدة (الجولة 8):** `scrimSheet`، `scrimDialog`، `dangerOutlineBorder`، `dangerSurface`، `starGold`، `greenLight`، `neutralFill`، `softBlue`، `accentViolet`، `controlOff`، `growTrack`، `brandFlash`، `scrimSoft`، `sessionSurface`، `sessionOutline` (مع رموز `KioskPalette` للكشك). استخدمها بدل الخام/الشفافية؛ التفاصيل في `docs/CONTRAST.md` §6.

## 1) تشريح شاشة البروتوتايب (الترتيب والطبقات)

```html
<section class="pa-screen">                      <!-- حاوية الشاشة -->
  <div class="pa-bg" data-bg="green">…b1..b5…</div>   <!-- خلفية خضراء + دوائر، z=0 -->
  <header class="pa-appbar">…</header>          <!-- شريط علوي عائم، z=20 -->
  <div class="pa-scroll">                       <!-- التمرير، z=1 -->
    <div class="pa-page">
      <div class="pa-cover"><div class="pa-cover-inner">…</div></div>
      <div class="pa-sheet">…grip + المحتوى…</div>
    </div>
  </div>
  <div class="pa-dockwrap">…</div>              <!-- الشريط السفلي، z=25 -->
  <div class="pa-fabwrap">…</div>               <!-- الزر العائم، z=26 -->
  <div class="pa-ovl-host">…</div>              <!-- الأوراق/الحوارات -->
</section>
```

## 2) القيم الحرفية من CSS

### 2.1 الخلفية `.pa-bg`
- الطبقة: `top: -70px; left:0; right:0; height: coverH + 200px; background: #00A572; overflow: hidden`.
- الحركة: الطبقة `translateY(scrollY * 0.40)`. كل دائرة إضافية `translate(scrollY * kx, scrollY * ky)`.
- الدوائر (داخل الطبقة، إحداثيات نسبية لعرض الطبقة):

| # | القياس | الموضع | الشكل | اللون (green) | kx | ky |
|---|---|---|---|---|---|---|
| b1 | 250×250 | right -92, top 12 | دائرة | `#12B07C` | -0.14 | 0.10 |
| b2 | 128×128 | left -46, top 154 | دائرة | `rgba(255,201,77,.36)` | 0.12 | 0.22 |
| b3 | 86×86 | left 38%, top 34 | دائرة | `rgba(255,255,255,.10)` | -0.06 | 0.08 |
| b4 | 54×54 | right 26%, top 30 | squircle 20 | `rgba(255,255,255,.15)` | 0.10 | -0.06 |
| b5 | 290×290 | left -120, top -120 | دائرة بإطار 26 | إطار `rgba(255,255,255,.08)` بلا تعبئة | 0.08 | -0.04 |

- أنماط `data-bg` (فروق عن green):
  - `teal`: b2 = `rgba(255,201,77,.30)`.
  - `amber`: b2 = `rgba(255,201,77,.50)`.
  - `deep`: الخلفية `#008F67`، b1 = `#00A572`.
  - `ink`: الخلفية `#004C69` (`--teal`)، b1 = `#0A5C7C`، b2 = `rgba(0,165,114,.38)`، b5 إطار `rgba(255,255,255,.07)`.

### 2.2 الغلاف `.pa-cover` / `.pa-cover-inner`
- ارتفاع الغلاف: `--cover-h` (سمة `meta.coverH` أو `view.coverH`). في التطبيق: افتراضي `RaqimCoverScaffold.coverHeight` = **260** (وافتراضي `RaqimBackdrop.coverHeight` = **298** = 260 + 38 تقريبًا لهندسة الدوائر). القيم القديمة 220/252/270 مرفوعة إلى سياسة الجولة 8:
  - **معادلة السياسة لكل شاشة**: `height = even(round(oldBase × 1.185))` محصورًا في **[260, 324]**؛ الترحيب (a2) = **560**؛ الكشك (s8) = **0** (كامل الشاشة). تمرير القيمة نفسها إلى `RaqimBackdrop` عبر `coverHeight`.
  - أمثلة منقولة: b1 298 · b2 320 · b3 284 · b4 308 · b5 308 · b6 306 · b7 298 · b8 260 · c1/c3 306 · c2 270 · c4 292 · a2 560 · تركيب الشاشات يمرّر القيمة المحسوبة فعلًا.
- الداخلي: `height:100%; padding: 94px 18px 30px; color:#fff`.
  - في التطبيق: `94px` تشمل شريط الحالة الوهمي (20px) → **top = MediaQuery.padding.top + 74**، يسار/يمين 18، أسفل 30.
- تحويل الغلاف مع التمرير: `translateY(sy * 0.16)` و`opacity = 1 - p * 1.08` حيث `p = clamp(sy / solidAt, 0, 1)` و`solidAt = max(56, coverH - 108)`.

### 2.3 عناصر الغلاف `.cv-*` (كل النصوص بيضاء إلا `.amber`)

| العنصر | القياس (CSS) | الخصائص |
|---|---|---|
| `.cv-badge` | h 30، padding 0 10 | خلفية `rgba(255,255,255,.16)`، إطار 1.5 `rgba(255,255,255,.25)`، радиус 999، نص 11 w800 أبيض، أيقونة 14، فجوة 5. `.amber`: خلفية `var(--sun)` بلا إطار ونص `var(--ink)`. |
| `.cv-title` | نص 22 w800 | سطر 1.32، أبيض (يوجد استخدام inline 24px). |
| `.cv-sub` | نص 12.5 w500 | سطر 1.65، `rgba(255,255,255,.88)`، margin-top 3، **`maxLines: 2`** (ellipsis). |
| `.cv-hello small` | 11.5 w700 | `rgba(255,255,255,.82)`، سطر 1.4، أيقونة 14، فجوة 5، `maxLines: 1`. |
| `.cv-hello h1` | 25 w800 | سطر 1.3، أبيض، margin-top 2، `maxLines: 3`. الاسم المميز بلون `var(--sun)` (`AppColors.sun`). |
| `.cv-hello p` | 12.5 w500 | `rgba(255,255,255,.88)`، سطر 1.6، margin-top 3، `max-width: 30ch` (~220px). |
| `.cv-chips` | Wrap | فجوة 6، margin-top 10. |
| `.cv-chip` | h 30، padding 0 10 | خلفية `rgba(255,255,255,.15)`، радиус 999، نص 11 w800 أبيض، أيقونة 13. |
| `.cv-card` | padding 11 12 | خلفية `rgba(255,255,255,.15)`، إطار 1.5 `rgba(255,255,255,.22)`، радиус 25.2، نص أبيض. |
| `.cv-metrics` | flex، فجوة 8، mt 12 | `max-width: 68%`. |
| `.cv-metric` | flex 1، padding 8 9 9 | خلفية `rgba(255,255,255,.16)`، радиус 22.4. الرقم 18 w800 LTR tabular؛ التسمية 10.5 w700 `rgba(255,255,255,.82)`. `.amber`: خلفية `var(--sun)` ونص `var(--ink)` والتسمية `rgba(14,46,58,.78)`. |
| `.cv-char` | عرض **104** | `position:absolute; left: 8; bottom: 30; z:3`؛ `.sm` عرض **96** bottom 30 left 8؛ `.xs` عرض **88**، bottom **32**، left 10؛ `.right` right 8 (left:auto). |

> ملاحظة: `.cv-badge`, `.cv-chips`, `.cv-card`, `.cv-metrics` أعلاه **legacy**؛ لا تُستخدم في الأغلفة الجديدة (سياسة «عنوان + سطر meta واحد») لكن مكوّناتها تبقى عامة في `raqim_cover.dart` للتوافق.

- **الشخصيات**: `RaqimPose` من `assets/character/*.svg`، بلا تلوين. الحركة: `.pa-char.bob` (طفو 3.8s على الحاوية + ميل 6.5s على الصورة)، `slow` يبطئ الميل إلى 8s فقط، `idle` ميل 6.5s فقط. النقر: نقزة `.82s` + ميل + فقاعة نص.
  - **مقاسات الجولة 8**: +20% عن القديم (86/80/72 → **104/96/88**، والقمم 24/24/26 → **30/30/32**)؛ سقف **148** لأغلفة المحتوى و**182** للترحيب (مثل 158/182). يُمرَّر `width` صريحًا وغالبًا `bottom: 30` (32 لـ xs). `left` كما في البروتوتايب (8 أو 10 لـ xs؛ الترحيب `left: 2`).
  - **حجز مسار الشخصية**: شخصية جهة البداية (يسار RTL) تشغل المسار الأيسر → مرّر عرضها إلى `RaqimCoverHello(endReserve: charWidth)`؛ شخصية `.right`/`atEnd` لا تحتاج حجزًا.
  - **محتوى الغلاف الجديد**: العنوان + سطر meta واحد فقط ( العنوان قد يكون `Hello` مع `subtitle` أو `RaqimCoverTitle` + `RaqimCoverSub`)؛ لا kicker ولا badge ولا chips ولا metrics ولا أسطر فرعية إضافية.
- `.cv-logo`: ارتفاع 40 (شعار أبيض، `RaqimLogo` إن وُجد).

### 2.4 الورقة `.pa-sheet`
- `margin-top: -24px` (تطفو فوق الغلاف)، خلفية `var(--bg)` = `AppColors.surfacePage` (#F8F6F0).
- الحواف العلوية: `border-radius: 39.2px 39.2px 0 0` (`RoundedSuperellipseBorder` أعلى فقط، `RaqimRadii.r7` = 39.2؛ وهذا شكل ورقة `RaqimCoverScaffold`؛ الورقة السفلية في `app_theme` و`AdaptiveSheet` تستخدم `squircleTop(RaqimRadii.r8)` = 56، وحوار `AdaptiveSheet` مركزي `r7` = 39.2).
- الظل: `RaqimShadows.sheet` (`--sh-sheet`: `0x80023626`, `(0,-10)`, blur 16.5, spread -22) على `ShapeDecoration` الخاص بشرائح الورقة/الورقة المنبثقة؛ الظل العلوي يظهر فوق الغلاف ولا يُقصّ.
- الحشوة: `12px 16px 118px` (مع دوك أو FAB، وكذلك مع `reserveDock: true` حين يستضيف الشل الدوك كطبقة overlay خارجية فوق الصفحة فيبقى ممر الدوك 118px محفوظًا)، أو أسفل 44 إن لا دوك ولا FAB ولا استضافة، و`.flush` أسفل 40. أضف `MediaQuery.padding.bottom` عند الحاجة.
- `.pa-grip`: 42×5، radius 999، لون `var(--line3)` (#CBE0D8)، `margin: 2px auto 14px`.
- `min-height: 380px` للمحتوى.

### 2.5 الشريط العلوي `.pa-appbar`
- `position:absolute; top:0; left:0; right:0; z:20; padding: 5px 12px 8px; color:#fff; border-bottom: 1.5px solid transparent`.
- انتقال 0.28s لـ background/color/border. عند `is-solid`: الخلفية `var(--bg)`، اللون `var(--ink)`، حد سفلي `var(--line)`.
- الصف `.pa-ab-row`: flex، gap 8، ارتفاع 46، margin-top 1.
- `.pa-ab-title`: flex 1، محاذاة يمين، 16.5 w800، سطر 1.3، ellipsis؛ `small` 10.5 w600، opacity .74، سطر 1.25، margin-top -2. يظهر (opacity 0→1، translateY 6→0، 0.25s/0.4s soft) عند `is-solid` أو دائمًا إذا `.always` (شاشات الرجوع/barAlways).
- `.ab-btn`: 40×40، squircle 16.8، إطار 1.5 `rgba(255,255,255,.28)`، خلفية `rgba(255,255,255,.16)`، أيقونة 20 بيضاء، ضغط scale .88. عند `is-solid`: خلفية `var(--paper)`، إطار `var(--line2)`، لون `var(--ink)`. النقطة `.ab-dot`: 8×8 أعلى-left (top 8,left 9)، خلفية amber، إطار 2 بلون الغلاف (green) ثم paper عند solid.
- `.ab-avatar`: 40 دائرة، خلفية `var(--sun)`، نص `var(--ink)` 14 w800، إطار 2 `rgba(255,255,255,.6)` ثم `var(--line2)` عند solid.
- `.ab-pill`: ارتفاع 34، padding 0 11، radius 999، خلفية `rgba(255,255,255,.17)`، إطار 1.5 `rgba(255,255,255,.25)`، أبيض 11.5 w800؛ عند solid: خلفية `var(--green-l)`، بلا إطار، نص `var(--green-d)`.
- زر الرجوع يستخدم أيقونة `arrow-right` (سهم يشير لليمين في RTL) بقياس 20.

### 2.6 سلوك التمرير (من `syncScroll` في `tajriba.js`)
- `solidAt = max(56, coverH - 108)`; `p = clamp(sy / solidAt, 0, 1)`; `isScrolled = sy > 8`; `isSolid = sy >= solidAt`.
- إخفاء الشريط السفلي والزر العائم عند النزول: `delta > 4 && sy > 118` → مخفي؛ `delta < -4` → ظاهر؛ قرب القاع (`sy >= maxScrollExtent - 24`) → ظاهر. (فقط عند وجود دوك أو FAB.)
- انتقالات الإخفاء: دوك `transform: translateY(118%)` 0.48s soft + opacity 0.28s؛ FAB `translateY(146px)` 0.46s soft + opacity 0.26s.
- دخول الدوك عند كل شاشة: `dockIn`: من `translateY(34px) scale(.94)` وشفافية 0 → 1، مدة 0.62s soft.
- دخول FAB: `fabIn`: من `translateY(22px) scale(.6)` وشفافية 0 → 1، مدة 0.6s soft بتأخير 0.12s.
- دخول الصفحة (`.pa-page.is-entering`): push: من `translateX(-26px) scale(.984)` opacity 0، مدة 500ms soft؛ تبويب: `translateY(14px) scale(.988)`، 380ms؛ pop: `translateX(-22px) scale(.986)`، 500ms.

### 2.7 الحركة (من `tajriba-motion.js` و CSS)
- **الظهور المتتالي** `[data-reveal]`: من `opacity 0; translateY(16px) scale(.988)` إلى `opacity 1; none`؛ الشفافية 0.5s بمنحنى out، التحويل 0.58s بمنحنى soft، بتأخير `min(index,5) * 42ms`.
- **العدّاد** `[data-count]`: 900ms (افتراضي)، `easeOutCubic` (`1-(1-t)^3`)، تنسيق `en-US` بفواصل آلاف وفواصل عشرية `decimals` مع prefix/suffix.
- **نمو الأشرطة** `[data-grow]`: `scaleX(0) → scaleX(p)`، 780ms soft، تأخير 100ms، أصل التحويل جهة البداية (يمين RTL).
- **الشخصيات**: `charSway` 6.5s: `rotate(-1.8deg) translateY(0)` ↔ `rotate(2.2deg) translateY(-2px)`؛ `charFloat` 3.8s: `translateY(0) rotate(-.6deg)` ↔ `translateY(-7px) rotate(.8deg)`؛ أصل التحويل `50% 94%`. `charHop` 0.82s spring: `(0: 1,1)` → `(22%: y2, scale 1.06,.93)` → `(55%: y-20, .97,1.05)` → `(78%: y1, 1.04,.96)` → `(100%: 1,1)`؛ `charTilt` 0.82s: `0 → -5° (30%) → 4° (65%) → 0`.
- **فقاعة الشخصية** `.char-bubble`: خلفية paper، نص ink، إطار 1.5 line، حواف `22.4 22.4 22.4 8`، padding 7 11 8، نص 11.5 w800، تظهر من `translateY(8px) scale(.82)` خلال 0.42s spring (0.18s opacity)، تبقى 1500ms ثم تختفي.
- **الكونفيتي**: 26 جسيمًا (افتراضي) حول `(0.5w, 0.42h)`، أحجام 6–12، ألوان `#00A572, #F59E0B, #FFC94D, #0B7194, #007E59, #DCEEF5`، انطلاق بزاوية -160°..-20°، سرعة 90–240، `dx=cos*sp, dy=sin*sp-70`، سقوط 130–260، دوران ±(180..540)، مدة 850–1270ms، منحنى `cubic-bezier(.15,.62,.3,1)`، مفتاح 0.38 عند `(dx, dy)` ثم `(dx*1.15, dy+fall)`.
- **منحنيات `RaqimMotion` يجب أن تطابق البروتوتايب**: out `(.22,1,.36,1)`؛ soft `(.32,1.25,.5,1)`؛ spring `(.34,1.56,.64,1)`؛ snap `(.2,0,0,1)`؛ in `(.5,0,.75,0)`.
- **FAB**: `.pa-fab` 54×54، radius 27 squircle، خلفية `var(--fab)` = `#009A6C` (`AppColors.greenFab`)، أيقونة 24 بيضاء. القائمة: كل عنصر `.fab-act` ارتفاع 44، pill بيضاء بإطار line، نص 12.5 w800 ink، padding 0 14 (7 للطرف الأيقونة)، أيقونة داخل دائرة 30.
- **بدون هالة**: أي `fabHalo`/`pa-fab-halo` غير منقول.

### 2.8 مطابقة الخطوط (تُستخدم رموز `RaqimType` فقط — ممنوع `fontSize:` خام)
| البروتوتايب | الرمز |
|---|---|
| 25 / 24 | `RaqimType.h1` (26) |
| 22 | `RaqimType.h2` (22) |
| 18 | `RaqimType.h3` (19) |
| 16.5 | `RaqimType.title` (17) |
| 14 / 13.5 | `RaqimType.bodySm`/`body` بحسب السياق |
| 12.5 / 12 | `RaqimType.bodySm` (13) أو `label` (12) |
| 11.5 / 11 | `RaqimType.label` (12) / `caption` (11) |
| 10.5 / 10 | `RaqimType.micro` (10) |
| 12.5 w800 | `RaqimType.buttonSm` (13) |

- الأرقام اللاتينية معزولة LTR: `textDirection: TextDirection.ltr` + `RaqimType.tabularFigures` عند الحاجة.
- الوزن الافتراضي من الرمز، ويُعدَّل بـ `copyWith(fontWeight: …)`.

## 3) عقود المكوّنات (لا تغيّر التوقيعات دون تحديث هذا الملف)

### 3.1 `lib/core/widgets/raqim_backdrop.dart`
```dart
enum RaqimBackdropVariant { green, teal, amber, deep, ink }

class RaqimBackdrop extends StatelessWidget {
  const RaqimBackdrop({
    super.key,
    this.variant = RaqimBackdropVariant.green,
    this.coverHeight = 298,
    this.scrollOffset = 0,
  });
  final RaqimBackdropVariant variant;
  final double coverHeight;
  final double scrollOffset;
}
```
- يستقبل قيود `Positioned.fill` من الأب ويقيس نفسه عليها؛ ممنوع `Semantics`/النقر.
- عند `RaqimMotion.reduced(context)` يُستخدم `scrollOffset = 0`.
- الأداء: `RepaintBoundary` + `ClipRect`، تحريك بـ`Transform.translate` فقط دون إعادة تخطيط.

### 3.2 `lib/core/widgets/raqim_cover.dart`
```dart
const double kRaqimCoverTopGap = 74; // + MediaQuery.padding.top

class RaqimCoverBody extends StatelessWidget { // غلاف المحتوى: حشوة افتراضية (18, topInset+74, 18, 30)
  const RaqimCoverBody({super.key, required this.children, this.crossAxisAlignment = CrossAxisAlignment.start, this.padding});
  final List<Widget> children; final CrossAxisAlignment crossAxisAlignment; final EdgeInsetsGeometry? padding;
}
class RaqimCoverHello extends StatelessWidget {
  const RaqimCoverHello({super.key, required this.title, this.highlight, this.subtitle, this.kicker, this.kickerIcon, this.endReserve = 0});
  // endReserve: عرض مسار الشخصية على جهة النهاية (يسار RTL) لتفادي تراكب النص معها.
  // العنوان maxLines 3، subtitle (meta) maxLines 2، kicker maxLines 1 — كلها ellipsis.
}
class RaqimCoverBadge extends StatelessWidget {
  const RaqimCoverBadge({super.key, required this.label, this.iconName, this.amber = false});
}
class RaqimCoverChip extends StatelessWidget {
  const RaqimCoverChip({super.key, required this.label, this.iconName});
}
class RaqimCoverChips extends StatelessWidget {
  const RaqimCoverChips({super.key, required this.children});
}
class RaqimCoverTitle extends StatelessWidget {
  const RaqimCoverTitle({super.key, required this.text, this.large = false, this.maxLines = 3});
}
class RaqimCoverSub extends StatelessWidget {
  const RaqimCoverSub({super.key, required this.text, this.ltr = false, this.maxLines = 2});
}
class RaqimCoverCard extends StatelessWidget {
  const RaqimCoverCard({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 11)});
}
class RaqimCoverMetrics extends StatelessWidget { // Row داخل ConstrainedBox(maxWidth: 68%)
  const RaqimCoverMetrics({super.key, required this.children});
}
class RaqimCoverMetric extends StatelessWidget {
  const RaqimCoverMetric({super.key, required this.value, required this.label, this.amber = false});
}
```
- أيقونات: `RaqimIcon(iconName, size: …, color: …)` من `core/icons/raqim_icons.dart`.
- كل النصوص تُقصّ/تلتف بأمان عند 320px وtextScale 1.3.

### 3.3 `lib/core/widgets/raqim_cover_scaffold.dart`
```dart
class RaqimCoverScaffold extends StatefulWidget {
  const RaqimCoverScaffold({
    super.key,
    this.coverHeight = 260,
    this.backdrop = RaqimBackdropVariant.green,
    this.title = '',
    this.subtitle,
    this.showBack = false,
    this.onBack,
    this.leading,
    this.actions = const <Widget>[],
    this.barAlways = false,
    this.cover = const SizedBox.shrink(),
    this.slivers = const <Widget>[],
    this.noGrip = false,
    this.flush = false,
    this.sheetPadding,
    this.onRefresh,
    this.bottomBar,
    this.reserveDock = false,
    this.floatingActionButton,
    this.background = AppColors.surfacePage,
    this.resizeToAvoidBottomInset = true,
  });
}
```
- `reserveDock` (جديد): `true` عندما يستضيف الشل المدمج الدوك كطبقة overlay خارجية فوق الصفحة (`RaqimDockHost.isHosted`، انظر `docs/MOTION.md` §6) بدل `bottomBar` المحلي؛ يحتفظ بممر الدوك **118px** في حشوة الورقة، وإذا وُجد `bottomBar` محلي (شريط التحديد الجماعي) يرفعه إلى `86 + MediaQuery.padding.bottom` فوق الدوك المستضاف فلا يتداخلان.
- يبني `Scaffold` داخليًا (للـ keyboard insets والـ directionality) وخلفيته `background`، والجسم `Stack`:
  1. `Positioned.fill(child: IgnorePointer(child: RaqimBackdrop(variant:, coverHeight:, scrollOffset: sy)))`.
  2. `CustomScrollView` (مع `RefreshIndicator` إن وُجد `onRefresh`) يحتوي: غلافًا بارتفاع `coverHeight` (مع تجاوز 24px تحت الورقة: `SizedBox(height: coverHeight - 24)` + `OverflowBox` بارتفاع `coverHeight` + `Transform.translate(y: sy*0.16)` + `Opacity(1 - p*1.08)` حول `cover`) ثم `DecoratedSliver` بخلفية الورقة (`ShapeDecoration`، أعلى `RoundedSuperellipseBorder` 39.2، وظل `RaqimShadows.sheet`) وحشوتها + grip + `slivers`.
  3. شريط علوي عائم (overlay، `SafeArea(top: true)` + padding 5/12/8) مع `RaqimCoverBarState` (InheritedWidget) و`RaqimBarButton` / `RaqimBarAvatar` / `RaqimBarPill`.
  4. `bottomBar` في الأسفل (بدخول dockIn وإخفاء عند النزول) و`floatingActionButton` (`right: 14, bottom: 86 + MediaQuery.paddingOf(context).bottom`، بدخول fabIn وإخفاء عند النزول). إضافة الـ bottom inset تمنع تراكب الـ FAB مع الدوك عند inset 24 (فجوة 22px).
- `showBack`: زر رجوع `.ab-btn` يستدعي `onBack ?? () => Navigator.of(context).maybePop()`؛ العنوان يظهر دائمًا (`always`).
- بدون `showBack`: العنوان يظهر عند `is-solid` فقط ما لم يكن `barAlways`.
- حالات `is-solid` تتلاشى خلال 280ms (ألوان الشريط والأزرار).
- `RaqimCoverBarState`:
```dart
class RaqimCoverBarState extends InheritedWidget {
  static RaqimCoverBarState? maybeOf(BuildContext context);
  final double solid; // 0..1
}
class RaqimBarButton extends StatelessWidget { // .ab-btn + dot اختياري
  const RaqimBarButton({super.key, required this.iconName, this.onTap, this.dot = false, this.tooltip});
}
class RaqimBarAvatar extends StatelessWidget { // .ab-avatar
  const RaqimBarAvatar({super.key, required this.label, this.onTap, this.tooltip});
}
class RaqimBarPill extends StatelessWidget { // .ab-pill
  const RaqimBarPill({super.key, required this.label, this.iconName});
}
```
- الحركة: عند `RaqimMotion.reduced(context)` تُلغى انتقالات الدخول (تظهر العناصر فورًا بلا Ticker)؛ تحويلات التمرير تبقى.
- اختبارات إلزامية: الارتفاع، الورقة، الـ grip، ظهور العنوان/الـ solid عند السحب، زر الرجوع، إخفاء الدوك/FAB عند النزول وظهورهما عند الصعود، تقليل الحركة، 320px + 1.3 بلا overflow.

### 3.4 `lib/core/widgets/raqim_reveal.dart` + `raqim_count_up.dart` + `raqim_grow.dart` + `raqim_feedback.dart`
```dart
class RaqimReveal extends StatefulWidget { // data-reveal
  const RaqimReveal({super.key, required this.child, this.index = 0, this.delay, this.play = true});
  final Widget child; final int index; final Duration? delay; final bool play;
}
class RaqimCountUp extends StatefulWidget { // data-count
  const RaqimCountUp({super.key, required this.value, this.prefix = '', this.suffix = '', this.decimals = 0, this.duration = RaqimMotion.countUp, this.delay = Duration.zero, this.style, this.textAlign, this.textDirection = TextDirection.ltr, this.countOnce = false});
  final num value; final String prefix; final String suffix; final int decimals;
  final Duration duration; final Duration delay; final TextStyle? style; final TextAlign? textAlign; final TextDirection? textDirection; final bool countOnce;
}
class RaqimGrow extends StatefulWidget { // data-grow
  const RaqimGrow({super.key, required this.child, this.value = 1.0, this.delay, this.index = 0, this.duration = RaqimMotion.grow});
  final Widget child; final double value; final Duration? delay; final int index; final Duration duration;
}
// RaqimFeedback (lib/core/widgets/raqim_feedback.dart):
class RaqimFadePop extends StatefulWidget { // دخول صغير: opacity 0→1 + scale .9→1 + translateY 8→0
  const RaqimFadePop({super.key, required this.child, this.delay = Duration.zero, this.duration = RaqimMotion.fadePop, this.alignment = Alignment.center, this.fromScale = 0.9, this.rise = 8});
}
class RaqimShake extends StatefulWidget { // اهتزاز تحقق: 0,-6,5,-4,3,0
  const RaqimShake({super.key, required this.child, this.trigger, this.amplitude = 6, this.enabled = true});
}
```
- `RaqimReveal`: تأخير = `delay ?? min(index,5) * 42ms` (`RaqimMotion.stagger`)؛ opacity 500ms `RaqimMotion.out`؛ transform 580ms `RaqimMotion.soft` من `translateY(16) scale(.988)`؛ يتجاهل الحركة عند reduced (يعرض الطفل فورًا).
- `RaqimCountUp`: يبدأ من 0 ويعرض النهائي فورًا عند reduced؛ يُنسّق مثل `en-US` (فواصل آلاف، `decimals` منازل) بأرقام لاتينية؛ يستخدم `RaqimType.tabularFigures` عند غياب `style`. `countOnce: true` يعدّ 0→أول قيمة مرة واحدة ثم تُثبَّت أي قيمة لاحقة فورًا (بلا إعادة عدّ ولا ticker) — لبطاقات الإحصاءات.
- `RaqimGrow`: `Transform.scale(alignment: AlignmentDirectional.centerStart, scaleX: t*value)`؛ عند reduced `scaleX: value`. `delay == null` → `RaqimMotion.growDelay + index.clamp(0,8) * 30ms` (`kRaqimGrowStaggerStep`) للتأخير المتتابع.
- `RaqimFadePop`: 450ms (`RaqimMotion.fadePop`) بمنحنى `spring` بمتحكم واحد يحتوي التأخير؛ عند reduced الإطار النهائي بلا ticker؛ لإعادة التشغيل مرّر `key` جديدًا (مثل `ValueKey('sel-${count}')`).
- `RaqimShake`: 420ms (`RaqimMotion.shake`) عند تغيّر `trigger` (`!=`) بمفاتيح `0,-6,5,-4,3,0` ومقياس `amplitude/6`؛ أول بناء لا يهتز؛ عند reduced يُتخطّى بلا متحكم.

### 3.5 `lib/core/widgets/raqim_character.dart` + `raqim_cover_character.dart` + `raqim_confetti.dart`
```dart
enum RaqimCharacterMotion { none, sway, float, bob } // sway = idle؛ float = طفو فقط؛ bob = طفو + ميل
class RaqimCharacter extends StatefulWidget {
  const RaqimCharacter({super.key, required this.pose, this.size = 140, this.semanticLabel, this.motion = RaqimCharacterMotion.none, this.slow = false, this.say = const <String>[], this.onTap, this.hopOnAppear = false});
}
enum RaqimCoverCharSize { md, sm, xs } // 104 / 96 / 88 (قمم 30 / 30 / 32؛ يسار 8 / 8 / 10)
class RaqimCoverCharacter extends StatelessWidget { // Positioned جاهز داخل Stack الغلاف
  const RaqimCoverCharacter({super.key, required this.pose, this.size = RaqimCoverCharSize.md, this.atEnd = false, this.motion = RaqimCharacterMotion.bob, this.slow = false, this.say = const <String>[], this.semanticLabel, this.width, this.bottom, this.left, this.right, this.hopOnAppear = false});
}
class RaqimConfetti { static Future<void> show(BuildContext context, {double x = .5, double y = .42, int count = 26}); }
```
- `RaqimCharacter` تبقى متوافقة: `motion: none` و`say` فارغة ⇒ نفس الشجرة السابقة (`SvgPicture` بعرض/ارتفاع `size`).
- النقر (إن وُجد `say` أو `onTap`): نقزة 820ms spring (`RaqimMotion.hop`) + ميل + فقاعة (آخر نص بالتناوب من `say` مثل `kRaqimCharPhrases = ['بالتوفيق!', 'أحسنت!', 'استمر، أنت رائع', 'رقيم معك دائمًا']`) تظهر خلال 450ms `charPop` (شفافية 180ms) وتبقى 1500ms ثم تختفي؛ بلا حركة عند reduced. الحلقات الزخرفية (الطفو/الميل) تتطلب `RaqimMotion.ambient(context)` (اختبار: `debugAmbientInTests` / `RaqimCharacter.debugAmbientLoopsInTests`).
- `hopOnAppear: true` (على `RaqimCharacter` أو `RaqimCoverCharacter`): نقزة 820ms spring **مرة واحدة** عند أول بناء (لأصناف البروتوتايب `hop` مثل `thumbs-up` في a4)؛ تنتهي وتستقر، وبلا Ticker عند reduced.
- `RaqimCoverCharacter`: `Positioned(left/right, bottom, width)` وفق `cv-char`؛ العرض افتراضًا **`104/96/88`** (md/sm/xs) و`width` الاختياري يتجاوزه (مثل 158/182 في الترحيب، وقيم المحتوى +20% بسقف 148)، و`left`/`right`/`bottom` الاختيارية تتجاوز مواضع المكتبة (الافتراضي left 8/8/10، right 8، bottom **30/30/32**)؛ القيم الصريحة لا تُقصّ؛ يمرّر `semanticLabel` (وإلا زخرفي).
- `RaqimConfetti.show`: يُدخل طبقة في `Overlay` الجذر (IgnorePointer)، يرسم الجسيمات بـ`CustomPainter` + `AnimationController` واحد ≤1400ms ثم يزيل نفسه؛ لا يفعل شيئًا عند reduced.

### 3.6 `lib/core/widgets/raqim_page_transitions.dart` + `lib/core/widgets/raqim_fab.dart` + `raqim_motion.dart`
```dart
enum RaqimPageTransitionMode { push, tab } // push = 500ms (page)، tab = 380ms (tab)
class RaqimPageTransitionsBuilder extends PageTransitionsBuilder { const RaqimPageTransitionsBuilder({RaqimPageTransitionMode mode = RaqimPageTransitionMode.push}); }
class RaqimTabTransitionsBuilder extends RaqimPageTransitionsBuilder { const RaqimTabTransitionsBuilder(); } // mode: tab
RaqimPageTransitionsBuilder raqimPageTransitionsBuilderFor(RaqimPageTransitionMode mode);
class RaqimTabEntrance extends StatefulWidget {
  const RaqimTabEntrance({super.key, required this.child});
}
class RaqimFab extends StatefulWidget {
  const RaqimFab({super.key, this.iconName = RaqimIcons.plus, this.onPressed, this.actions = const <RaqimFabAction>[], this.tooltip});
}
class RaqimFabAction { const RaqimFabAction({required this.label, required this.iconName, required this.onPressed}); }
```
- `enum RaqimPageTransitionMode { push, tab }` (`push` = `RaqimMotion.page` 500ms، `tab` = `RaqimMotion.tab` 380ms).
- `RaqimPageTransitionsBuilder({mode = push})`: دخول push `translateX(-26) scale(.984) → none` + opacity 0→1، 500ms `RaqimMotion.soft` (عكسي بمنحنى in)؛ يُسجَّل لكل المنصات في `PageTransitionsTheme` داخل `lib/core/theme/app_theme.dart`.
- `RaqimTabTransitionsBuilder`: دخول تبويب `translateY(14) scale(.988) → none` + opacity 0→1، 380ms soft (عكسي in)، يقوده `animation` الخاص بالمسار؛ `raqimPageTransitionsBuilderFor(mode)` يختار الباني.
- `app_router.dart`: `_raqimPage(state, child, {mode})` يستخدم `CustomTransitionPage` بمدة الوضع؛ **13 جذر دوك** بتبويب 380ms (`/my-progress*`, `/teacher/{today,students,account}`, `/admin/{courses,students,content,system,account}`) وباقي المسارات push 500ms. قائمة مسارات التبويب في `test/raqim_route_duration_test.dart`.
- `RaqimTabEntrance`: `translateY(14) scale(.988) → none` + opacity 0→1، 380ms `RaqimMotion.tab` عند أول بناء (لبوابات التبويب داخل الشاشة).
- `RaqimFab`: 54×54 squircle 27، `AppColors.greenFab`، أيقونة بيضاء 24، **بلا ظل/هالة** (`RaqimShadows.fab` غير مطبَّق)؛ قائمة الإجراءات (إن وُجدت) pill بيضاء فوق الزر بفجوة 9 (نفس حركة البروتوتايب).
- `RaqimMotion`: تصحيح `soft`, `spring`, `snap`, `inCurve` للقيم الحرفية أعلاه وتحديث `test/raqim_motion_test.dart` و`docs/MOTION.md`.

### 3.7 تكامل الشاشات الجذرية مع الهيكل (الطالب كنموذجًا)
- `AdminShell`/`StudentShell`/`TeacherShell`: على العريض يضيفون `ResponsiveShell` بالـ rail. على الضيق يستضيفون **دوكًا واحدًا ثابتًا** فوق صفحات التبويبات الجذرية فقط: `RaqimDockHost(hosted: true)` + `Stack` يعرض `StudentDock`/`TeacherDock`/`AdminDock` في `Positioned(bottom: 0)` (طبقة overlay لا تستهلك تخطيطًا؛ تبقى شريحتها الخضراء منزلقة بين التبويبات). صفحات التفاصيل تحصل على `hosted: false` وبلا دوك. لا شريط علوي ولا عنوان من الشل.
- الشاشة الجذرية تبني الإطار كاملًا وتُسقط دوكها المحلي عند الاستضافة (مع بقائه للتركيب المستقل):
```dart
final compact = ResponsiveScope.of(context).isCompact;
final hostedDock = compact && RaqimDockHost.isHosted(context);
RaqimCoverScaffold(
  coverHeight: 298,                 // المعادلة: even(round(oldBase × 1.185)) clamp [260, 324]
  title: '...',
  actions: [
    const ModeSwitcher(),           // أولًا دائمًا (يظهر فقط عند تعدد الأوضاع)
    RaqimBarButton(iconName: RaqimIcons.bell, dot: true, onTap: ...),
    RaqimBarAvatar(label: 'أ', onTap: ...),
  ],
  cover: Stack(children: [
    RaqimCoverHello(title: '...', subtitle: 'سطر meta واحد', endReserve: 148),
    const RaqimCoverCharacter(pose: RaqimPose.readRug, width: 148, bottom: 30),
  ]),
  slivers: [SliverToBoxAdapter(child: ConnectivityBanner()), ...],
  bottomBar: hostedDock
      ? null
      : (compact ? const StudentDock(selectedIndex: 0) : null),
  reserveDock: hostedDock,          // يحفظ ممر 118px ويرفع شريط التحديد إلى 86+inset
);
```
- التبويبات ومساراتها في `lib/features/student/presentation/student_navigation.dart` (`studentTabs`، `studentDestinations`، `StudentDock`، `studentRootIndexForPath` للمطابقة التامة للجذور؛ ونظيراتها في `teacher_navigation.dart` و`admin_navigation.dart`).
- الشاشات الجذرية الثلاث عشرة (5 إدارة + 5 طالب + 3 معلم) كلها تتبع النمط أعلاه؛ على التركيب المستقل (اختبارات/مسار مباشر) يبقى الدوك المحلي.
- `bottomBar` يُوضع ملتصقًا بأسفل الشاشة (بلا حشوة من الإطار)؛ `RaqimDock` يوفّر حشوته الخاصة (12/10 + SafeArea)، وظلّه `RaqimShadows.dock`، وشريحة نشطة واحدة `AppColors.greenDeep` بحواف `r4` عليها `RaqimShadows.dockOn` فقط عند السكون، وحواف الإطار `r7`. حركته الكاملة (انزلاق 420ms `spring`، نوافذ اللون/التسمية/الأيقونة، الضغط `.93`، reduced فوري) في `docs/MOTION.md` §6.
- `ConnectivityBanner`: `gap = 12` ثابت داخل الفرع offline فقط (`Padding(bottom: gap)`)؛ عند الاتصال `SizedBox.shrink` فينهار الفراغ عبر `AnimatedSize` (لا فراغ محجوز ولا حاجة إلى `SizedBox(height:12)` عند الاستدعاء). الشكل `RaqimRadii.squircle(r1)` بإطار amber.
- اختبار قياس الشريط السفلي: `test/raqim_cover_scaffold_test.dart`.

### 3.8 مكوّنات الحركة والتفاعل (الجولة 8)

```dart
// lib/core/widgets/raqim_tabs.dart
class RaqimTabSpec { const RaqimTabSpec({required this.key, required this.label, this.iconName, this.semanticsLabel}); }
class RaqimSlidingTabs extends StatelessWidget {
  const RaqimSlidingTabs({super.key, required List<RaqimTabSpec> tabs, required int selectedIndex, required ValueChanged<int> onChanged, bool expanded = true, bool dense = false, String? semanticsLabel, Color indicatorColor = AppColors.cta, Color backgroundColor = AppColors.soft, double gap = 2, EdgeInsets padding = const EdgeInsets.all(4)});
  static const Duration indicatorMove = Duration(milliseconds: 460);
  static const Duration indicatorWidth = Duration(milliseconds: 420);
}
// lib/core/widgets/raqim_scan_line.dart
class RaqimScanLine extends StatefulWidget {
  const RaqimScanLine({super.key, Color color = AppColors.brand, double lineHeight = 2.5, Duration duration = RaqimMotion.scan, bool active = true});
}
// lib/core/widgets/adaptive_sheet.dart
Future<T?> showRaqimSheet<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true, Color barrierColor = AppColors.scrimSheet, String? barrierLabel, bool useRootNavigator = false});
Future<T?> showRaqimDialog<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true, Color barrierColor = AppColors.scrimDialog, String? barrierLabel, bool useRootNavigator = true});
Future<T?> showAppSheet<T>({ ... }); // توقيع قديم، يحوّل إلى showRaqimSheet/showRaqimDialog + RaqimShadows.sheet
```
- `RaqimSlidingTabs`: مسار `AppColors.soft` squircle `r3`، مؤشر `AppColors.cta` squircle `r2` يتحرك 460ms `spring` وعرضه 420ms `soft`؛ التبويب 38px (34 dense) بنص `buttonSm` + tabular أبيض على cta و`FittedBox(scaleDown)`؛ `key` يبقى على التبويب القابل للنقر (لذا `find.byKey(ValueKey('course-tab-x'))` يعمل)؛ عند reduced `Duration.zero`.
- `RaqimScanLine`: يملأ صندوقه (`Positioned.fill`/`SizedBox`) بمسح علوي↔سفلي بمدى `RaqimMotion.scan` (2200ms) **فقط** إذا `active && RaqimMotion.ambient(context)`؛ وإلا خط ثابت في المنتصف بلا ticker (شاشة الكشك/ماسح الباركود).
- `showRaqimSheet`: مسار ورقة سفلية (`squircleTop(RaqimRadii.r8)`، slide 106%→0 بـ `sheetIn` 560 `soft`، عكسي `sheetOut` 280 `inCurve`، خلفية معتمة `AppColors.scrimSheet` + `backdropIn` 300)؛ السحب للأسفل للإغلاق؛ النقر على الحاجز يغلق؛ عند reduced مدة صفر. الباني يملك السطح كاملًا؛ الورقة كاملة الارتفاع → `SizedBox.expand`.
- `showRaqimDialog`: حوار مركزي `squircle(RaqimRadii.r7)`، تكبير .86→1 بـ `dialogIn` 460 `spring` + تلاشٍ `dialogFade` 220 (عكسي 220)، حاجز `AppColors.scrimDialog`؛ عند reduced فوري. أما `showAppSheet` التكيّفي (`AdaptiveSheet`) فيختار ورقة سفلية `squircleTop(r8)` على الضيق وحوارًا `r7` على العريض/الكثيف (`forceDialog`) مع `RaqimShadows.sheet` على السطحين.
- كلاهما يحمل `RaqimShadows.sheet` على السطح الخارجي (`showAppSheet` و`RaqimCoverScaffold` أيضاً).
- **تبديل الوضع**: `lib/shared/mode_switcher.dart` `const ModeSwitcher()` — حبة مقسّمة `الطالب / المشرف / المدرس` بارتفاع 34px (على نمط `.ab-pill`) تتبع `RaqimCoverBarState.solid`، مخفية عند `availableModes.length <= 1`، عرضها مُقيَّد بـ 40% من الشاشة + `FittedBox.scaleDown`؛ النقر ينقل إلى `profile.landingPathForMode(mode)` ثم `AuthCubit.switchMode(mode)`. (السطح يضبط الوضع عبر `surfaceRedirect`، والقدرات عبر `activeModeOf`/`canViewModuleInMode`؛ قدرات المعلم لا تتسرب لواجهة الإدارة).

## 4) قواعد الأداء والهوية
- **الظل الخفيف مسموح حصرًا عبر رموز `RaqimShadows`** على الأسطح المعتمدة: بطاقات/صفوف (`card`)، إحصاءات (`stat`)، تذاكر (`ticket`)، أوراق ونماذج (`sheet`)، دوك (`dock`/`dockOn`)، CTA أساسي (`cta`/`ctaSm`)، ملصق/جرس/شعار/نقطة (`sticker`/`bell`/`wordmark`/`dot`). **ممنوع** `BoxShadow` يدوي أو توهّج أو `BackdropFilter` (blur) أو تدرجات. الزر العائم مسطّح بلا هالة، واللوحات/البلاطات الداخلية مسطّحة. البطاقات العلوية المكتوبة يدويًا تحمل `RaqimShadows.card` (القائمة في §0-12).
- الأشكال `RoundedSuperellipseBorder` عبر `RaqimRadii.squircle(rN)` / `squircleTop(rN)` بمقياس `r1..r8`؛ الاستثناء الموثَّق `OutlineInputBorder` للحقول بعرض `r3`، والكبسولات/الحبوب/أطراف الأشرطة معفاة. `RoundedRectangleBorder` ممنوع خارج الثيم، وأسماء `xs..hero` ممنوعة في `lib` (aliases في `raqim_radii.dart` فقط).
- الألوان: لا `Color(0x...)`/`Colors.*`/`withValues(alpha:)`/`withOpacity(` خارج القائمة الحصرية في §0-12. استخدم `RaqimSurface.*.fill`/`on` للمحتوى على الأسطح الصلبة، و`AppColors`/رموز `KioskPalette` الصلبة مسبقة المزج بدل الطبقات الشفافة. لا `TextStyle(` خام خارج `raqim_type.dart`/PDF.
- لا `setState` لكل إطار في الشاشات؛ استخدم `AnimatedBuilder`/`ValueListenableBuilder` حول أجزاء الغلاف/الخلفية فقط مع `child` مخزّن.
- `RepaintBoundary` على الخلفية، ومكوّنات الحركة لا تشغّل Ticker عند `RaqimMotion.reduced`، ولا الحلقات الزخرفية إلا تحت `RaqimMotion.ambient(context)`.
- الشفافية مسموحة فقط في القائمة الحصرية أعلاه: `.pa-bg` والغلاف/الشرائح البيضاء والإقلاع وحواجز `adaptive_sheet` ورسّامي المخططات/الشرارات/الكونفيتي؛ وكل ما عداها صلب (بما في ذلك محتوى الميزات وأغطية الإدارة/الطالب/المعلم التي استُبدلت شفافيتها برموز `.on`/`greenDeep` الصلبة).

## 5) تعريف الإنجاز لكل وحدة
- `dart analyze` نظيف على الملفات المملوكة + اختباراتها.
- اختبارات الوحدة الجديدة تغطي: القيم البصرية الأساسية، السلوك، تقليل الحركة، 320px + textScale 1.3 بلا overflow.
- لا تعديل على أي ملف خارج قائمة الملكية.
