import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/sheet_search_field.dart';
import '../data/barcode_exporter.dart';
import '../data/barcode_pdf_builder.dart';
import '../domain/barcode_sheet_layout.dart';
import '../domain/barcode_student.dart';

/// Lets the user pick students and a sheet layout, then share or print the PDF.
Future<void> showBarcodeExportSheet(
  BuildContext context, {
  required String title,
  required List<BarcodeStudent> students,
}) async {
  final rows = BarcodeStudent.clean(students);
  if (rows.isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('لا يوجد طلاب بباركود للطباعة')),
      );
    return;
  }
  await showAppSheet<void>(
    context: context,
    maxWidth: 620,
    builder: (sheetContext) => _BarcodeExportSheet(
      title: title,
      students: rows,
      skipped: students.length - rows.length,
    ),
  );
}

class _BarcodeExportSheet extends StatefulWidget {
  const _BarcodeExportSheet({
    required this.title,
    required this.students,
    required this.skipped,
  });

  final String title;
  final List<BarcodeStudent> students;
  final int skipped;

  @override
  State<_BarcodeExportSheet> createState() => _BarcodeExportSheetState();
}

class _BarcodeExportSheetState extends State<_BarcodeExportSheet> {
  late final Set<int> _selected = {for (final s in widget.students) s.id};
  BarcodeSheetLayout _layout = BarcodeSheetLayout.cards;
  bool _busy = false;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  int get _count => _selected.length;

  List<BarcodeStudent> get _visible {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.students;
    return [
      for (final s in widget.students)
        if (s.displayName.toLowerCase().contains(q) ||
            s.code.toLowerCase().contains(q))
          s,
    ];
  }

  bool get _allSelected {
    final visible = _visible;
    return visible.isNotEmpty && visible.every((s) => _selected.contains(s.id));
  }

  bool get _anySelected => _visible.any((s) => _selected.contains(s.id));

  List<BarcodeStudent> get _chosen => [
    for (final s in widget.students)
      if (_selected.contains(s.id)) s,
  ];

  void _toggle(int id, bool? value) {
    setState(() {
      if (value ?? false) {
        _selected.add(id);
      } else {
        _selected.remove(id);
      }
    });
  }

  void _toggleAll() {
    setState(() {
      final visible = _visible;
      if (visible.isNotEmpty &&
          visible.every((s) => _selected.contains(s.id))) {
        _selected.removeAll(visible.map((s) => s.id));
      } else {
        _selected.addAll(visible.map((s) => s.id));
      }
    });
  }

  Rect? _shareBounds() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _export({required bool share}) async {
    if (_busy || _selected.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final pdf = await const BarcodePdfBuilder().build(
        students: _chosen,
        layout: _layout,
        title: widget.title,
      );
      const exporter = BarcodeExporter();
      if (share) {
        await exporter.share(pdf.bytes, bounds: _shareBounds());
      } else {
        await exporter.print(pdf.bytes);
      }
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${exporter.fileName()} · ${pdf.pageCount} صفحة'),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('تعذّر إنشاء ملف الباركودات: $error')),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final pages = _layout.pagesFor(_count);
    final fileName = const BarcodeExporter().fileName();

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: tokens.brandTint,
                    borderRadius: BorderRadius.circular(tokens.radiusSmall),
                    border: Border.all(color: tokens.brandBorder),
                  ),
                  child: Icon(
                    Icons.qr_code_2,
                    size: 20,
                    color: tokens.brandText,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'طباعة الباركودات',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: tokens.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'إغلاق',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'التخطيط',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final option in BarcodeSheetLayout.values) ...[
                  Expanded(
                    child: _LayoutChip(
                      option: option,
                      selected: option == _layout,
                      onTap: _busy
                          ? null
                          : () => setState(() => _layout = option),
                    ),
                  ),
                  if (option != BarcodeSheetLayout.values.last)
                    const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 12),
            SheetSearchField(
              key: const ValueKey('barcode-search'),
              controller: _search,
              hint: 'ابحث بالاسم أو الباركود',
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Checkbox(
                  value: _allSelected
                      ? true
                      : _anySelected
                      ? null
                      : false,
                  tristate: true,
                  visualDensity: VisualDensity.compact,
                  onChanged: _busy || _visible.isEmpty
                      ? null
                      : (_) => _toggleAll(),
                ),
                Expanded(
                  child: Text(
                    _query.trim().isEmpty
                        ? (_allSelected ? 'إلغاء الكل' : 'تحديد الكل')
                        : (_allSelected
                              ? 'إلغاء تحديد الظاهر'
                              : 'تحديد الظاهر'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$_count / ${widget.students.length}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: _visible.isEmpty
                  ? SizedBox(
                      height: 72,
                      child: Center(
                        child: Text(
                          'لا نتائج',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: tokens.textMuted),
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _visible.length,
                      separatorBuilder: (context, index) =>
                          Divider(height: 1, color: tokens.borderStructural),
                      itemBuilder: (context, index) {
                        final student = _visible[index];
                        return CheckboxListTile(
                          value: _selected.contains(student.id),
                          onChanged: _busy
                              ? null
                              : (value) => _toggle(student.id, value),
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            student.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: tokens.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          subtitle: Text(
                            student.code,
                            textDirection: TextDirection.ltr,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: tokens.textMuted),
                          ),
                        );
                      },
                    ),
            ),
            if (widget.skipped > 0) ...[
              const SizedBox(height: 6),
              Text(
                'استُثني ${widget.skipped} بلا باركود',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: tokens.surfaceSubtle,
                borderRadius: BorderRadius.circular(tokens.radiusSmall),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 16,
                    color: tokens.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.left,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '$pages صفحة · A4',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _count == 0 || _busy
                        ? null
                        : () => _export(share: false),
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: const Text('طباعة'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: tokens.textPrimary,
                      side: BorderSide(color: tokens.borderStructural),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusSmall),
                      ),
                      textStyle: Theme.of(context).textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: 'مشاركة PDF ($_count)',
                    icon: Icons.ios_share,
                    loading: _busy,
                    onPressed: _count == 0 || _busy
                        ? null
                        : () => _export(share: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LayoutChip extends StatelessWidget {
  const _LayoutChip({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final BarcodeSheetLayout option;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? tokens.brandTint : Colors.transparent,
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
          border: Border.all(
            color: selected ? tokens.brandBorder : tokens.borderStructural,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              option.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: selected ? tokens.brandText : tokens.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${option.cols}×${option.rows} · ${option.perPage}',
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: tokens.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
