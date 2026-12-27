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

## 4) الهوية المسطّحة = أداء أفضل

- **ممنوع:** `BoxShadow`، `BackdropFilter`، `RadialGradient/LinearGradient` للخلفيات، `Opacity` متحرك على محتوى كبير، `ClipPath` مخصص لكل بطاقة.
- الحواف الناعمة تُرسم بـ `RaqimRadii.squircle(r)` التي تستخدم `RoundedSuperellipseBorder` الأصلية في Flutter (بدون painter/مسار إضافي).
- الأيقونات عبر `RaqimIcon` (`flutter_svg` يخزّن الصورة المتجهية المفكوكة لكل أصل) ومع ثوابت `RaqimIcons.*`.
- الظل/العمق يُستبدلان بحدود رفيعة `#E9F0EC` وخلفيات `paper/soft/التصبغات`.

## 5) الحركة

- المدد من `RaqimMotion` فقط (120/200/320/480/720ms)، وبلا حلقات زخرفية على مسار التمرير.
- احترم `RaqimMotion.reduced(context)` وأرجع الطفل ثابتًا بدون `AnimationController`.
- تحرير المتحكمات (`dispose`) وعدم تشغيل مؤقتات أثناء إخفاء الشاشة.

## 6) الحزم والأصول

- لا حزم UI جديدة لهذه الموجات؛ الموجود يكفي (`flutter_svg`, `flutter_bloc`, `go_router`, `fl_chart`).
- أصول الهوية خفيفة: 101 أيقونة ≈ 31KB، 16 شخصية ≈ 413KB، 5 خطوط ≈ 850KB.
- عند إضافة أصل جديد: ضعه في مجلد مُعلن في `pubspec.yaml` ولا تكرّر ملفًا موجودًا.

## 7) قائمة تدقيق قبل كل Commit

- [ ] `flutter analyze` بلا أي ملاحظة.
- [ ] `flutter test` أخضر بالكامل (وليس فقط اختبارات المكوّن الجديد).
- [ ] لا `BoxShadow` / `BackdropFilter` / `LinearGradient` جديدة في الملفات المعدّلة.
- [ ] لا `fontSize:` رقمي خارج `RaqimType`.
- [ ] كل قائمة بيانات طويلة `ListView.builder`.
- [ ] الحركات تمرّ عبر `RaqimMotion` وتتوقف عند `reduced`.
- [ ] لا `print`/`debugPrint` جديدة في مسار البناء.
- [ ] عند تعديل `pubspec.yaml` أو الأصول: تشغيل `flutter pub get` وإدراج `pubspec.lock` إن تغيّر.
