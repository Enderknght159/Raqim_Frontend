import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/features/admin/domain/admin_models.dart';
import 'package:raqim/features/admin/presentation/widgets/selection_action_bar.dart';
import 'package:raqim/features/admin/presentation/widgets/student_selection.dart';
import 'package:raqim/features/admin/presentation/widgets/student_tile.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';

AdminStudentRow _row({
  int id = 1,
  String name = 'عبد الله أحمد',
  List<String> teams = const ['حلقة أ', 'حلقة ب', 'حلقة ج'],
  String barcode = 'B-12',
  int? year = 2012,
  bool active = true,
  StudentCounters? counters,
}) {
  return AdminStudentRow(
    id: id,
    name: name,
    teamNames: teams.join(' · '),
    teamList: teams,
    barcode: barcode,
    yearOfBirth: year,
    active: active,
    counters: counters,
  );
}

Widget _app(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('AdminStudentTile', () {
    testWidgets('shows first team + count and the year/barcode meta', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: AdminStudentTile(
              student: _row(),
              onBarcode: () {},
              onWhatsApp: () {},
            ),
          ),
        ),
      );

      expect(find.text('حلقة أ +2'), findsOneWidget);
      expect(find.text('2012'), findsOneWidget);
      expect(find.textContaining('B-12'), findsOneWidget);
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
      expect(find.textContaining('ميلاد'), findsNothing);
      expect(find.textContaining('رقم'), findsNothing);
      expect(find.byIcon(Icons.chevron_left), findsNothing);
    });

    testWidgets('barcode and WhatsApp sit together at the far end', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 390,
              child: AdminStudentTile(
                student: _row(),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      final nameX = tester.getCenter(find.text('عبد الله أحمد')).dx;
      final qrX = tester
          .getCenter(find.byKey(AdminStudentTile.barcodeKey(1)))
          .dx;
      final waX = tester
          .getCenter(find.byKey(AdminStudentTile.whatsAppKey(1)))
          .dx;

      // RTL: the end (left) is a smaller dx. WhatsApp is outermost.
      expect(waX, lessThan(qrX));
      expect(qrX, lessThan(nameX));
      expect((qrX - waX).abs(), lessThanOrEqualTo(44));
      expect(find.byIcon(Icons.more_vert), findsNothing);
    });

    testWidgets('QR is stronger than the subdued WhatsApp tint', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: AdminStudentTile(
              student: _row(),
              onBarcode: () {},
              onWhatsApp: () {},
            ),
          ),
        ),
      );

      final tokens = AppTokens.light;
      final qr = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(AdminStudentTile.barcodeKey(1)),
          matching: find.byType(Icon),
        ),
      );
      final whatsApp = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(AdminStudentTile.whatsAppKey(1)),
          matching: find.byType(Icon),
        ),
      );

      expect(qr.color, tokens.textSecondary);
      expect(whatsApp.color, WhatsAppColors.green.withValues(alpha: 0.55));
      expect(find.byTooltip('عرض الباركود'), findsOneWidget);
      expect(find.byTooltip('واتساب'), findsOneWidget);
    });

    testWidgets('hides WhatsApp when the caller reports no eligible number', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: AdminStudentTile(
              student: _row(),
              onBarcode: () {},
              onWhatsApp: () {},
              hasWhatsApp: false,
            ),
          ),
        ),
      );

      expect(find.byKey(AdminStudentTile.barcodeKey(1)), findsOneWidget);
      expect(find.byKey(AdminStudentTile.whatsAppKey(1)), findsNothing);
    });

    testWidgets('hides the QR action when the student has no barcode', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: AdminStudentTile(
              student: _row(barcode: ''),
              onBarcode: () {},
              onWhatsApp: () {},
            ),
          ),
        ),
      );

      expect(find.byKey(AdminStudentTile.barcodeKey(1)), findsNothing);
      expect(find.byKey(AdminStudentTile.whatsAppKey(1)), findsOneWidget);
    });

    testWidgets('selection overlays the avatar without changing row height', (
      tester,
    ) async {
      Widget tile({required bool selecting, required bool selected}) => _app(
        Center(
          child: SizedBox(
            width: 390,
            child: AdminStudentTile(
              key: const Key('tile'),
              student: _row(),
              leading: const Icon(Icons.emoji_events, key: Key('medal')),
              selecting: selecting,
              selected: selected,
              onTap: () {},
              onBarcode: () {},
              onWhatsApp: () {},
            ),
          ),
        ),
      );

      await tester.pumpWidget(tile(selecting: false, selected: false));
      final normalHeight = tester.getSize(find.byKey(const Key('tile'))).height;

      await tester.pumpWidget(tile(selecting: true, selected: true));
      final selectingHeight = tester
          .getSize(find.byKey(const Key('tile')))
          .height;

      expect(selectingHeight, normalHeight);
      expect(find.byKey(const Key('medal')), findsOneWidget);
      expect(find.byKey(AdminStudentTile.checkboxKey(1)), findsOneWidget);
      // The action pair stays in the tree (faded) so the row does not reflow.
      expect(find.byKey(AdminStudentTile.barcodeKey(1)), findsOneWidget);
    });

    testWidgets('does not overflow at 320px with a long name', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 320,
              child: AdminStudentTile(
                student: _row(name: 'عبد الرحمن عبد الله محمد الأحمدي الطويل'),
                leading: const SizedBox(
                  width: 24,
                  child: Text('1', textAlign: TextAlign.center),
                ),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('320px fits QR + WhatsApp without the duplicate menu', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 320,
              child: AdminStudentTile(
                student: _row(name: 'عبد الرحمن عبد الله محمد الأحمدي الطويل'),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(
        tester.getSize(find.byKey(AdminStudentTile.barcodeKey(1))).width,
        40,
      );
      expect(
        tester.getSize(find.byKey(AdminStudentTile.whatsAppKey(1))).width,
        40,
      );
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
    });

    testWidgets('shows counters in the meta line when there is room', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 390,
              child: AdminStudentTile(
                student: _row(
                  counters: const StudentCounters(
                    memorizedPages: 84,
                    attendedSessions: 31,
                    testedJuz: 4,
                  ),
                ),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
      expect(find.byIcon(Icons.event_available_outlined), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.text('31'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides counters and does not overflow at 320px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 320,
              child: AdminStudentTile(
                student: _row(
                  name: 'عبد الرحمن عبد الله محمد الأحمدي الطويل',
                  counters: const StudentCounters(
                    memorizedPages: 84,
                    attendedSessions: 31,
                  ),
                ),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
      expect(find.byIcon(Icons.cake_outlined), findsOneWidget);
      expect(find.byKey(AdminStudentTile.barcodeKey(1)), findsOneWidget);
    });

    testWidgets('metaWidget replaces the default meta line at 360px', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 360,
              child: AdminStudentTile(
                student: _row(name: 'عبد الرحمن عبد الله محمد الأحمدي الطويل'),
                meta: 'meta-not-used',
                metaWidget: Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: const [
                    _MetaSample(icon: Icons.star_rounded, value: '30'),
                    _MetaSample(icon: Icons.percent_rounded, value: '90%'),
                    _MetaSample(icon: Icons.menu_book_outlined, value: '12'),
                    _MetaSample(icon: Icons.auto_stories_outlined, value: '2'),
                  ],
                ),
                leading: const SizedBox(width: 24, child: Text('1')),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('meta-not-used'), findsNothing);
      for (final (icon, value) in const [
        (Icons.star_rounded, '30'),
        (Icons.percent_rounded, '90%'),
        (Icons.menu_book_outlined, '12'),
        (Icons.auto_stories_outlined, '2'),
      ]) {
        expect(find.byIcon(icon), findsOneWidget);
        expect(find.text(value), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('never fakes counters when the payload omits them', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 390,
              child: AdminStudentTile(
                student: _row(),
                onBarcode: () {},
                onWhatsApp: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.menu_book_outlined), findsNothing);
      expect(find.byIcon(Icons.event_available_outlined), findsNothing);
    });
  });

  group('StudentSelectionController', () {
    test('begin, toggle and visible select-all keep hidden selections', () {
      final controller = StudentSelectionController();
      final hidden = _row(id: 3);
      final first = _row(id: 1);
      final second = _row(id: 2);

      controller.begin(hidden.id, hidden);
      expect(controller.active, isTrue);
      expect(controller.ids, {3});

      controller.toggle(2, second);
      expect(controller.ids, {3, 2});
      controller.toggle(2, second);
      expect(controller.ids, {3});

      controller.selectAllVisible([first, second]);
      expect(controller.ids, {1, 2, 3});
      expect(controller.allVisibleSelected, isTrue);
      expect(controller.count, 3);

      controller.deselectVisible([1]);
      expect(controller.ids, {2, 3});
    });

    test('pruneTo drops hidden ids and exits when nothing remains', () {
      final controller = StudentSelectionController()
        ..begin(9, _row(id: 9))
        ..selectAllVisible([_row(id: 1), _row(id: 2)]);

      controller.pruneTo([1, 2]);
      expect(controller.ids, {1, 2});
      expect(controller.active, isTrue);

      controller.pruneTo([5]);
      expect(controller.count, 0);
      expect(controller.active, isFalse);
    });

    test('clear keeps the mode and end leaves it', () {
      final controller = StudentSelectionController()..begin(1, _row(id: 1));

      controller.clear();
      expect(controller.count, 0);
      expect(controller.active, isTrue);

      controller.end();
      expect(controller.active, isFalse);
      expect(controller.ids, isEmpty);
    });

    test('bumps a revision and notifies listeners', () {
      final controller = StudentSelectionController();
      var calls = 0;
      controller.addListener(() => calls++);
      final before = controller.revision;

      controller.begin(1, _row(id: 1));
      controller.toggle(2, _row(id: 2));

      expect(calls, 2);
      expect(controller.revision, greaterThan(before));
    });
  });

  group('StudentSelectionHeader', () {
    testWidgets('shows the count and selects only visible rows', (
      tester,
    ) async {
      final first = _row(id: 1);
      final second = _row(id: 2);
      final controller = StudentSelectionController()..begin(1, first);

      await tester.pumpWidget(
        _app(
          StudentSelectionHeader(
            controller: controller,
            visible: [first, second],
          ),
        ),
      );

      expect(find.text('1 محدد'), findsOneWidget);
      await tester.tap(find.byKey(StudentSelectionHeader.selectAllKey));
      await tester.pump();

      expect(controller.ids, {1, 2});
      expect(find.text('2 محدد'), findsOneWidget);
      expect(find.text('إلغاء التحديد'), findsOneWidget);

      await tester.tap(find.byKey(StudentSelectionHeader.closeKey));
      await tester.pump();
      expect(controller.active, isFalse);
    });

    testWidgets('fits 320px with a three-digit count and both actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final rows = [for (var i = 1; i <= 999; i++) _row(id: i)];
      final controller = StudentSelectionController()..begin(1, rows.first);
      controller.selectAllVisible(rows);

      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 320,
              child: StudentSelectionHeader(
                controller: controller,
                visible: rows,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('999 محدد'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(StudentSelectionHeader.closeKey)).width,
        greaterThanOrEqualTo(40),
      );
      expect(
        tester.getSize(find.byKey(StudentSelectionHeader.selectAllKey)).width,
        greaterThanOrEqualTo(40),
      );
      // Compact width uses an icon instead of the long text label.
      expect(find.text('إلغاء التحديد'), findsNothing);

      await tester.tap(find.byKey(StudentSelectionHeader.closeKey));
      await tester.pump();
      expect(controller.active, isFalse);
    });
  });

  group('SelectionActionBar', () {
    testWidgets('hides the overflow when no extra actions are supplied', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SelectionActionBar(
            barcode: SelectionAction(
              label: 'باركود',
              icon: Icons.qr_code_2,
              onPressed: () {},
            ),
          ),
        ),
      );

      expect(find.text('باركود'), findsOneWidget);
      expect(find.byKey(SelectionActionBar.moreKey), findsNothing);
    });

    testWidgets('shows supplied overflow actions', (tester) async {
      await tester.pumpWidget(
        _app(
          SelectionActionBar(
            barcode: SelectionAction(
              label: 'باركود',
              icon: Icons.qr_code_2,
              onPressed: () {},
            ),
            more: [
              SelectionAction(
                label: 'تعطيل',
                icon: Icons.pause_circle_outline,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      expect(find.byKey(SelectionActionBar.moreKey), findsOneWidget);
    });

    testWidgets(
      'opens a styled 320px sheet with icons and destructive tint, then closes',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var added = false;
        await tester.pumpWidget(
          _app(
            SelectionActionBar(
              barcode: SelectionAction(
                label: 'باركود',
                icon: Icons.qr_code_2,
                onPressed: () {},
              ),
              more: [
                SelectionAction(
                  label: 'إضافة إلى حلقة',
                  icon: Icons.group_add_outlined,
                  subtitle: 'حلقة أ',
                  onPressed: () => added = true,
                ),
                SelectionAction(
                  label: 'تعطيل',
                  icon: Icons.block,
                  subtitle: '3 طلاب',
                  destructive: true,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );

        await tester.tap(find.byKey(SelectionActionBar.moreKey));
        await tester.pumpAndSettle();

        expect(find.byKey(SelectionActionBar.sheetKey), findsOneWidget);
        expect(find.byIcon(Icons.group_add_outlined), findsOneWidget);
        expect(find.byIcon(Icons.block), findsOneWidget);
        expect(find.text('حلقة أ'), findsOneWidget);
        expect(find.text('3 طلاب'), findsOneWidget);

        final destructiveTitle = tester.widget<Text>(find.text('تعطيل'));
        expect(destructiveTitle.style?.color, AppTokens.light.dangerText);
        final destructiveTile = tester.widget<IconTile>(
          find.descendant(
            of: find.byKey(SelectionActionBar.actionKey(1)),
            matching: find.byType(IconTile),
          ),
        );
        expect(destructiveTile.color, AppTokens.light.dangerText);

        await tester.tap(find.byKey(SelectionActionBar.sheetCloseKey));
        await tester.pumpAndSettle();
        expect(find.byKey(SelectionActionBar.sheetKey), findsNothing);

        await tester.tap(find.byKey(SelectionActionBar.moreKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('إضافة إلى حلقة'));
        await tester.pumpAndSettle();
        expect(added, isTrue);
        expect(find.byKey(SelectionActionBar.sheetKey), findsNothing);
      },
    );
  });
}

class _MetaSample extends StatelessWidget {
  const _MetaSample({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon, size: 13), const SizedBox(width: 3), Text(value)],
    );
  }
}
