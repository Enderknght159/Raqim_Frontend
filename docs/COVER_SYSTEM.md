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
- ارتفاع الغلاف: `--cover-h` (سمة `meta.coverH` أو `view.coverH`، الافتراضي 220، والشائع 252 و270).
- الداخلي: `height:100%; padding: 94px 18px 30px; color:#fff`.
  - في التطبيق: `94px` تشمل شريط الحالة الوهمي (20px) → **top = MediaQuery.padding.top + 74**، يسار/يمين 18، أسفل 30.
- تحويل الغلاف مع التمرير: `translateY(sy * 0.16)` و`opacity = 1 - p * 1.08` حيث `p = clamp(sy / solidAt, 0, 1)` و`solidAt = max(56, coverH - 108)`.

### 2.3 عناصر الغلاف `.cv-*` (كل النصوص بيضاء إلا `.amber`)

| العنصر | القياس (CSS) | الخصائص |
|---|---|---|
| `.cv-badge` | h 30، padding 0 10 | خلفية `rgba(255,255,255,.16)`، إطار 1.5 `rgba(255,255,255,.25)`، радиус 999، نص 11 w800 أبيض، أيقونة 14، فجوة 5. `.amber`: خلفية `var(--sun)` بلا إطار ونص `var(--ink)`. |
| `.cv-title` | نص 22 w800 | سطر 1.32، أبيض (يوجد استخدام inline 24px). |
| `.cv-sub` | نص 12.5 w500 | سطر 1.65، `rgba(255,255,255,.88)`، margin-top 3. |
| `.cv-hello small` | 11.5 w700 | `rgba(255,255,255,.82)`، سطر 1.4، أيقونة 14، فجوة 5. |
| `.cv-hello h1` | 25 w800 | سطر 1.3، أبيض، margin-top 2. الاسم المميز بلون `var(--sun)` (`AppColors.sun`). |
| `.cv-hello p` | 12.5 w500 | `rgba(255,255,255,.88)`، سطر 1.6، margin-top 3، `max-width: 30ch` (~220px). |
| `.cv-chips` | Wrap | فجوة 6، margin-top 10. |
| `.cv-chip` | h 30، padding 0 10 | خلفية `rgba(255,255,255,.15)`، радиус 999، نص 11 w800 أبيض، أيقونة 13. |
| `.cv-card` | padding 11 12 | خلفية `rgba(255,255,255,.15)`، إطار 1.5 `rgba(255,255,255,.22)`، радиус 25.2، نص أبيض. |
| `.cv-metrics` | flex، فجوة 8، mt 12 | `max-width: 68%`. |
| `.cv-metric` | flex 1، padding 8 9 9 | خلفية `rgba(255,255,255,.16)`، радиус 22.4. الرقم 18 w800 LTR tabular؛ التسمية 10.5 w700 `rgba(255,255,255,.82)`. `.amber`: خلفية `var(--sun)` ونص `var(--ink)` والتسمية `rgba(14,46,58,.78)`. |
| `.cv-char` | عرض 86 | `position:absolute; left: 8; bottom: 24; z:3`؛ `.sm` عرض 80؛ `.xs` عرض 72، bottom 26، left 10؛ `.right` right 8 (left:auto). |

- **الشخصيات**: `RaqimPose` من `assets/character/*.svg`، بلا تلوين. الحركة: `.pa-char.bob` (طفو 3.8s على الحاوية + ميل 6.5s على الصورة)، `slow` يبطئ الميل إلى 8s فقط، `idle` ميل 6.5s فقط. النقر: نقزة `.82s` + ميل + فقاعة نص.
- `.cv-logo`: ارتفاع 40 (شعار أبيض، `RaqimLogo` إن وُجد).

### 2.4 الورقة `.pa-sheet`
- `margin-top: -24px` (تطفو فوق الغلاف)، خلفية `var(--bg)` = `AppColors.surfacePage` (#F8F6F0).
- الحواف العلوية: `border-radius: 39.2px 39.2px 0 0` (squircle 39.2).
- الحشوة: `12px 16px 118px` (مع دوك أو FAB)، أو أسفل 44 إن لا دوك ولا FAB، و`.flush` أسفل 40. أضف `MediaQuery.padding.bottom` عند الحاجة.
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
    this.coverHeight = 252,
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
  const RaqimCoverHello({super.key, required this.title, this.highlight, this.subtitle, this.kicker, this.kickerIcon});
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
  const RaqimCoverSub({super.key, required this.text, this.ltr = false, this.maxLines = 3});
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
    this.coverHeight = 220,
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
    this.floatingActionButton,
    this.background = AppColors.surfacePage,
    this.resizeToAvoidBottomInset = true,
  });
}
```
- يبني `Scaffold` داخليًا (للـ keyboard insets والـ directionality) وخلفيته `background`، والجسم `Stack`:
  1. `Positioned.fill(child: IgnorePointer(child: RaqimBackdrop(variant:, coverHeight:, scrollOffset: sy)))`.
  2. `CustomScrollView` (مع `RefreshIndicator` إن وُجد `onRefresh`) يحتوي: غلافًا بارتفاع `coverHeight` (مع تجاوز 24px تحت الورقة: `SizedBox(height: coverHeight - 24)` + `OverflowBox` بارتفاع `coverHeight` + `Transform.translate(y: sy*0.16)` + `Opacity(1 - p*1.08)` حول `cover`) ثم `DecoratedSliver` بخلفية الورقة وحوافها العلوية 39.2 وحشوتها + grip + `slivers`.
  3. شريط علوي عائم (overlay، `SafeArea(top: true)` + padding 5/12/8) مع `RaqimCoverBarState` (InheritedWidget) و`RaqimBarButton` / `RaqimBarAvatar` / `RaqimBarPill`.
  4. `bottomBar` في الأسفل (بدخول dockIn وإخفاء عند النزول) و`floatingActionButton` (`right: 14, bottom: 86`، بدخول fabIn وإخفاء عند النزول).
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

### 3.4 `lib/core/widgets/raqim_reveal.dart` + `raqim_count_up.dart` + `raqim_grow.dart`
```dart
class RaqimReveal extends StatefulWidget { // data-reveal
  const RaqimReveal({super.key, required this.child, this.index = 0, this.delay, this.play = true});
  final Widget child; final int index; final Duration? delay; final bool play;
}
class RaqimCountUp extends StatefulWidget { // data-count
  const RaqimCountUp({super.key, required this.value, this.prefix = '', this.suffix = '', this.decimals = 0, this.duration = const Duration(milliseconds: 900), this.delay = Duration.zero, this.style, this.textAlign, this.textDirection = TextDirection.ltr});
  final num value; final String prefix; final String suffix; final int decimals;
  final Duration duration; final Duration delay; final TextStyle? style; final TextAlign? textAlign; final TextDirection? textDirection;
}
class RaqimGrow extends StatefulWidget { // data-grow
  const RaqimGrow({super.key, required this.child, this.value = 1.0, this.delay = const Duration(milliseconds: 100), this.duration = const Duration(milliseconds: 780)});
  final Widget child; final double value; final Duration delay; final Duration duration;
}
```
- `RaqimReveal`: تأخير = `delay ?? min(index,5) * 42ms`؛ opacity 500ms `RaqimMotion.out`؛ transform 580ms `RaqimMotion.soft` من `translateY(16) scale(.988)`؛ يتجاهل الحركة عند reduced (يعرض الطفل فورًا).
- `RaqimCountUp`: يبدأ من 0 ويعرض النهائي فورًا عند reduced؛ يُنسّق مثل `en-US` (فواصل آلاف، `decimals` منازل) بأرقام لاتينية؛ يستخدم `RaqimType.tabularFigures` عند غياب `style`.
- `RaqimGrow`: `Transform.scale(alignment: AlignmentDirectional.centerStart, scaleX: t*value)`؛ عند reduced `scaleX: value`.

### 3.5 `lib/core/widgets/raqim_character.dart` + `raqim_cover_character.dart` + `raqim_confetti.dart`
```dart
enum RaqimCharacterMotion { none, sway, float, bob } // sway = idle؛ float = طفو فقط؛ bob = طفو + ميل
class RaqimCharacter extends StatefulWidget {
  const RaqimCharacter({super.key, required this.pose, this.size = 140, this.semanticLabel, this.motion = RaqimCharacterMotion.none, this.slow = false, this.say = const <String>[], this.onTap, this.hopOnAppear = false});
}
enum RaqimCoverCharSize { md, sm, xs } // 86 / 80 / 72
class RaqimCoverCharacter extends StatelessWidget { // Positioned جاهز داخل Stack الغلاف
  const RaqimCoverCharacter({super.key, required this.pose, this.size = RaqimCoverCharSize.md, this.atEnd = false, this.motion = RaqimCharacterMotion.bob, this.slow = false, this.say = const <String>[], this.semanticLabel, this.width, this.bottom, this.left, this.right, this.hopOnAppear = false});
}
class RaqimConfetti { static Future<void> show(BuildContext context, {double x = .5, double y = .42, int count = 26}); }
```
- `RaqimCharacter` تبقى متوافقة: `motion: none` و`say` فارغة ⇒ نفس الشجرة السابقة (`SvgPicture` بعرض/ارتفاع `size`).
- النقر (إن وُجد `say` أو `onTap`): نقزة 820ms spring + ميل + فقاعة (آخر نص بالتناوب) تظهر 1500ms ثم تختفي؛ بلا حركة عند reduced.
- `hopOnAppear: true` (على `RaqimCharacter` أو `RaqimCoverCharacter`): نقزة 820ms spring **مرة واحدة** عند أول بناء (لأصناف البروتوتايب `hop` مثل `thumbs-up` في a4)؛ تنتهي وتستقر، وبلا Ticker عند reduced.
- `RaqimCoverCharacter`: `Positioned(left/right, bottom, width)` وفق `cv-char`؛ العرض افتراضًا `86/80/72` (md/sm/xs) و`width` الاختياري يتجاوزه (مثل 158 في a2، 118/116/114/112/110/108/96/92/84 في أغلفة أخرى)، و`left`/`right`/`bottom` الاختيارية تتجاوز مواضع المكتبة (الافتراضي left 8/10، bottom 24/26)؛ يمرّر `semanticLabel` (وإلا زخرفي).
- `RaqimConfetti.show`: يُدخل طبقة في `Overlay` الجذر (IgnorePointer)، يرسم الجسيمات بـ`CustomPainter` + `AnimationController` واحد ≤1400ms ثم يزيل نفسه؛ لا يفعل شيئًا عند reduced.

### 3.6 `lib/core/widgets/raqim_page_transitions.dart` + `lib/core/widgets/raqim_fab.dart` + `raqim_motion.dart`
```dart
class RaqimPageTransitionsBuilder extends PageTransitionsBuilder { const RaqimPageTransitionsBuilder(); }
class RaqimTabEntrance extends StatefulWidget {
  const RaqimTabEntrance({super.key, required this.child});
}
class RaqimFab extends StatefulWidget {
  const RaqimFab({super.key, this.iconName = RaqimIcons.plus, this.onPressed, this.actions = const <RaqimFabAction>[], this.tooltip});
}
class RaqimFabAction { const RaqimFabAction({required this.label, required this.iconName, required this.onPressed}); }
```
- `RaqimPageTransitionsBuilder`: دخول `translateX(-26) scale(.984) → none` + opacity 0→1، 500ms `RaqimMotion.soft` (عكسي بمنحنى in)؛ يُسجَّل لكل المنصات في `PageTransitionsTheme` داخل `lib/core/theme/app_theme.dart`.
- `RaqimTabEntrance`: `translateY(14) scale(.988) → none` + opacity 0→1، 380ms soft عند أول بناء (لبوابات التبويب).
- `RaqimFab`: 54×54 squircle 27، `AppColors.greenFab`، أيقونة بيضاء 24، بلا ظل/هالة؛ قائمة الإجراءات (إن وُجدت) pill بيضاء فوق الزر بفجوة 9 (نفس حركة البروتوتايب).
- `RaqimMotion`: تصحيح `soft`, `spring`, `snap`, `inCurve` للقيم الحرفية أعلاه وتحديث `test/raqim_motion_test.dart` و`docs/MOTION.md`.

### 3.7 تكامل الشاشات الجذرية مع الهيكل (الطالب كنموذجًا)
- `StudentShell` (`lib/features/student/presentation/student_shell.dart`) لم يعد يملك شريطًا علويًا ولا عنوانًا ولا دوكًا: على الضيق يعيد `ResponsiveScope(child)` فقط، وعلى العريض يضيف `ResponsiveShell` بالـ rail.
- الشاشة الجذرية تبني الإطار كاملًا:
```dart
final compact = ResponsiveScope.of(context).isCompact;
RaqimCoverScaffold(
  coverHeight: 252,                 // من البروتوتايب لكل شاشة
  title: '...',
  actions: [
    RaqimBarButton(iconName: RaqimIcons.bell, dot: true, onTap: ...),
    RaqimBarAvatar(label: 'أ', onTap: ...),
  ],
  cover: Stack(children: [
    RaqimCoverBody(children: [...]),
    const RaqimCoverCharacter(pose: RaqimPose.readRug),
  ]),
  slivers: [SliverToBoxAdapter(child: ConnectivityBanner()), ...],
  bottomBar: compact ? const StudentDock(selectedIndex: 0) : null,
);
```
- التبويبات ومساراتها في `lib/features/student/presentation/student_navigation.dart` (`studentTabs`، `studentDestinations`، `StudentDock`).
- `bottomBar` يُوضع ملتصقًا بأسفل الشاشة (بلا حشوة من الإطار)؛ `RaqimDock` يوفّر حشوته الخاصة (12/10 + SafeArea).
- اختبار قياس الشريط السفلي: `test/raqim_cover_scaffold_test.dart`.

## 4) قواعد الأداء
- لا `setState` لكل إطار في الشاشات؛ استخدم `AnimatedBuilder`/`ValueListenableBuilder` حول أجزاء الغلاف/الخلفية فقط مع `child` مخزّن.
- `RepaintBoundary` على الخلفية، ومكوّنات الحركة لا تشغّل Ticker عند `RaqimMotion.reduced`.
- لا ظلال ولا تدرجات ولا `BackdropFilter`.
- الشفافية مسموحة فقط داخل الخلفية (`.pa-bg`) ونصوص الغلاف/الشرائح البيضاء كما في البروتوتايب.

## 5) تعريف الإنجاز لكل وحدة
- `dart analyze` نظيف على الملفات المملوكة + اختباراتها.
- اختبارات الوحدة الجديدة تغطي: القيم البصرية الأساسية، السلوك، تقليل الحركة، 320px + textScale 1.3 بلا overflow.
- لا تعديل على أي ملف خارج قائمة الملكية.
