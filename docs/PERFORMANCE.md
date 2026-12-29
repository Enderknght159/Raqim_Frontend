# الأداء — قواعد ملزمة لواجهات رقيم

> الأداء أولوية مساوية لمنطق التطبيق. كل موجة واجهات يجب أن تلتزم بهذه القواعد وتُثبت `flutter analyze` نظيفًا و`flutter test` أخضر قبل الدفع.

## 1) الثيم والخطوط

- `AppTheme.light()` يُبنى **مرة واحدة** ويُخزَّن في `static final`؛ لا تُستدعى `ThemeData(...)` داخل `build`.
- كل الخطوط من `RaqimType` (Baloo Bhaijaan 2، 5 أوزان TTF فقط)؛ لا تحميل خطوط شبكية ولا أنماط `TextStyle` جديدة داخل قوائم.
- قصّ تحجيم النظام يتم مرة واحدة في جذر `MaterialApp.router` (`RaqimType.clampScaler`).

## 2) البناء وإعادة البناء

- `const` لكل Widget/EdgeInsets/TextStyle/Color ممكن.
- افصل الأجزاء الثقيلة في Widgets مستقلة `const` أو `BlocBuilder`/`BlocSelector` ضيّق النطاق حتى لا يعيد الإدخال أو التمرير بناء الشاشة كلها.
- استخدم `MediaQuery.sizeOf(context)` / `devicePixelRatioOf(context)` بدل `MediaQuery.of(context)` عندما تحتاج قيمة واحدة (يربط إعادة البناء بحقل واحد فقط).
- لا تضع حسابات/فرزًا ثقيلًا داخل `build`؛ احفظ النتائج في الحالة أو في Cubit.
- لا تستخدم `MediaQuery.of(context).textScaleFactor` أو تحسب أحجام الخطوط من العرض.

## 3) القوائم والبيانات

- قوائم البيانات غير المحدودة (طلاب، دورات، إشعارات، سجلات، مستخدمون…) تستخدم `ListView.builder` / `SliverList.builder` وليس `ListView(children: [...])`.
- القوائم القصيرة الثابتة (< ~20 عنصرًا) يجوز فيها `children` إذا كانت عناصرها `const`.
- `AsyncView` يحتفظ بمنطق الكاش والبيانات القديمة (stale-while-revalidate)؛ لا تُستبدل بـ FutureBuilder جديد يفقد الكاش.
- الصور/الشخصيات: `RaqimCharacter` بحجم ثابت؛ لا تُبنَ SVG كنصوص في كل `build`.

## 4) الهوية المسطّحة + الظل الخفيف = أداء أفضل

- **ممنوع:** `BoxShadow` يدوي/مضمّن في أي ملف واجهة، `BackdropFilter`/blur، `RadialGradient/LinearGradient` للخلفيات، `Opacity` متحرك على محتوى كبير، `ClipPath` مخصص لكل بطاقة، وأي توهّج/هالة (`glow`/`halo`)؛ الزر العائم `RaqimFab` يبقى مسطّحًا، واللوحات/البلاطات الداخلية تبقى مسطّحة.
- **مسموح حصرًا:** الظل الخفيف عبر رموز `RaqimShadows` (`lib/core/theme/raqim_shadows.dart`، من `ui-lab/calm.css [data-sh="soft"]`) على الأسطح المعتمدة فقط: بطاقات/صفوف (`card`)، إحصاءات (`stat`)، تذاكر (`ticket`)، أوراق ونماذج (`sheet`)، دوك + العنصر النشط (`dock`/`dockOn`)، CTA أساسي (`cta`/`ctaSm`)، ملصق/جرس/شعار/نقطة (`sticker`/`bell`/`wordmark`/`dot`). مرّر القائمة `const` كاملة إلى `ShapeDecoration(shadows:)`/`BoxDecoration(boxShadow:)` أو انشرها `...RaqimShadows.card` مع الحدود.
- الحواف الناعمة تُرسم بـ `RaqimRadii.squircle(r)` / `squircleTop(r)` التي تستخدم `RoundedSuperellipseBorder` الأصلية في Flutter (بدون painter/مسار إضافي) بمقياس الهوية `r1..r8`. الاستثناء الموثَّق `OutlineInputBorder` للحقول (بعرض `RaqimRadii.r3`)، والكبسولات/الحبوب/أطراف الأشرطة معفاة. أسماء `xs..hero` ممنوعة في `lib` (aliases في `raqim_radii.dart` فقط).
- **الألوان بلا شفافية:** استخدم `RaqimSurface.*.fill`/`on` و`AppColors.*`/رموز `KioskPalette` الصلبة مسبقة المزج بدل `withValues(alpha:)`/`withOpacity(`؛ الشفافية مسموحة حصرًا في قائمة `docs/COVER_SYSTEM.md` §0-12 (الغلاف/الخلفية/الإطار، الإقلاع، حواجز `adaptive_sheet`، رسّامو `metric_charts`/`sparkline`/`raqim_confetti`). لا `Color(0x...)`/`Colors.*` خام ولا `TextStyle(` خام خارج نفس الاستثناءات (`raqim_type.dart`/PDF).
- الأيقونات عبر `RaqimIcon` (`flutter_svg` يخزّن الصورة المتجهية المفكوكة لكل أصل) ومع ثوابت `RaqimIcons.*`.
- العمق الأساسي يبقى بالحدود الرفيعة `#E9F0EC` وخلفيات `paper/soft/التصبغات`؛ الظل الخفيف إضافة هوية لا بديل عن الحدود.

## 5) الحركة

- المدد من `RaqimMotion` فقط: الأساسية `t1..t5` (120/200/320/480/720ms) **أو** الثوابت المسمّاة الحرفية (`revealOpacity` 500، `revealMove` 580، `stagger` 42، `tab` 380، `page` 500، `countUp` 900، `grow` 780، `sheetIn` 560، `sheetOut` 280، `dialogIn` 460، `dialogFade` 220، `fadePop` 450، `shake` 420، `scan` 2200 … انظر `docs/MOTION.md` §3). لا أرقام مدد يدوية.
- بلا حلقات زخرفية على مسار التمرير؛ الحركة إما استجابة لمرة واحدة أو حلقة محيط محصورة (الشخصية/ScanLine).
- احترم `RaqimMotion.reduced(context)` وأرجع الطفل ثابتًا بدون `AnimationController`؛ وكل حلقة زخرفية/محيطية تشترط `RaqimMotion.ambient(context)` (تُطفأ تلقائيًا تحت `flutter test` ما لم يُفعّل `RaqimMotion.debugAmbientInTests` في الاختبار فقط).
- المتحكمات تُحرَّر (`dispose`) وتتوقف عند اكتمال الحركة، ولا مؤقتات أثناء إخفاء الشاشة.

## 6) الحزم والأصول

- لا حزم UI جديدة لهذه الموجات؛ الموجود يكفي (`flutter_svg`, `flutter_bloc`, `go_router`, `fl_chart`).
- أصول الهوية خفيفة: 101 أيقونة ≈ 31KB، 16 شخصية ≈ 413KB، 5 خطوط ≈ 850KB.
- عند إضافة أصل جديد: ضعه في مجلد مُعلن في `pubspec.yaml` ولا تكرّر ملفًا موجودًا.

## 7) قائمة تدقيق قبل كل Commit

- [ ] `flutter analyze` بلا أي ملاحظة.
- [ ] `flutter test` أخضر بالكامل (وليس فقط اختبارات المكوّن الجديد).
- [ ] لا `BoxShadow(` مضمّن ولا `BackdropFilter`/blur ولا `LinearGradient` ولا توهّج جديدة؛ الظلال فقط عبر `RaqimShadows.<token>` على الأسطح المعتمدة.
- [ ] الأشكال `RaqimRadii.squircle(rN)`/`squircleTop(rN)` (الاستثناء `OutlineInputBorder` للحقول؛ بلا `RoundedRectangleBorder` أو `xs..hero`).
- [ ] لا `Color(0x...)`/`Colors.*`/`withValues(alpha:)`/`withOpacity(`/`TextStyle(` خام خارج استثناءات `COVER_SYSTEM.md` §0-12؛ النص الأبيض عبر `RaqimSurface.*.on`.
- [ ] لا `fontSize:` رقمي خارج `RaqimType` (إلا `PointsValue` القديم/PDF).
- [ ] كل قائمة بيانات طويلة `ListView.builder`.
- [ ] الحركات تمرّ عبر `RaqimMotion` (ثوابت `t*`/المسمّاة) وتتوقف عند `reduced`، والحلقات الزخرفية تتطلب `ambient(context)`.
- [ ] لا `print`/`debugPrint` جديدة في مسار البناء.
- [ ] عند تعديل `pubspec.yaml` أو الأصول: تشغيل `flutter pub get` وإدراج `pubspec.lock` إن تغيّر.
