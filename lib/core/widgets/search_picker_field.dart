import 'package:flutter/material.dart';

import 'package:raqim/core/widgets/adaptive_sheet.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_radii.dart';

/// Generic searchable picker field (no barcode): opens a bottom sheet with a
/// tolerant search over [items] and a lazy list (scales to large collections).
/// Used for teachers, subjects, teams and matns.
class SearchPickerField<T> extends StatelessWidget {
  const SearchPickerField({
    super.key,
    required this.items,
    required this.label,
    required this.titleBuilder,
    required this.subtitleBuilder,
    required this.value,
    required this.onChanged,
    this.emptyLabel = 'لا عناصر',
  });

  final List<T> items;
  final String label;
  final String Function(T item) titleBuilder;
  final String? Function(T item)? subtitleBuilder;
  final T? value;
  final ValueChanged<T> onChanged;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.r3,
      side: const BorderSide(color: AppColors.line2, width: 1.5),
    );
    return InkWell(
      customBorder: shape,
      onTap: () => _open(context),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: ShapeDecoration(
          color: AppColors.paper,
          shape: shape,
        ),
        child: Row(
          children: [
            const Icon(Icons.manage_search, size: 20, color: AppColors.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value == null ? label : titleBuilder(value as T),
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: value == null
                      ? AppColors.textMuted
                      : AppColors.ink,
                  fontWeight: value == null ? FontWeight.w400 : FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final result = await showAppSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _SearchPickerSheet<T>(
        items: items,
        titleBuilder: titleBuilder,
        subtitleBuilder: subtitleBuilder,
        value: value,
        label: label,
        emptyLabel: emptyLabel,
      ),
    );
    if (result != null) onChanged(result);
  }
}

class _SearchPickerSheet<T> extends StatefulWidget {
  const _SearchPickerSheet({
    required this.items,
    required this.titleBuilder,
    required this.subtitleBuilder,
    required this.value,
    required this.label,
    required this.emptyLabel,
  });

  final List<T> items;
  final String Function(T item) titleBuilder;
  final String? Function(T item)? subtitleBuilder;
  final T? value;
  final String label;
  final String emptyLabel;

  @override
  State<_SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<_SearchPickerSheet<T>> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // Documented exception: InputDecoration needs an InputBorder; the sheet
    // search uses identity mini-field radius r2 (22.4).
    final inputRadius = BorderRadius.circular(RaqimRadii.r2);
    final inputBorder = OutlineInputBorder(
      borderRadius: inputRadius,
      borderSide: const BorderSide(color: AppColors.line2, width: 1.5),
    );
    final q = _search.text.trim().toLowerCase();
    final results = q.isEmpty
        ? widget.items
        : widget.items
              .where(
                (i) =>
                    widget.titleBuilder(i).toLowerCase().contains(q) ||
                    (widget.subtitleBuilder?.call(i) ?? '')
                        .toLowerCase()
                        .contains(q),
              )
              .toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (context, controller) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              controller: _search,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              cursorColor: AppColors.greenDeep,
              style: textTheme.bodyLarge?.copyWith(color: AppColors.ink),
              decoration: InputDecoration(
                hintText: 'بحث في ${widget.label}',
                hintStyle: textTheme.bodyLarge?.copyWith(
                  color: AppColors.textMuted,
                ),
                filled: true,
                fillColor: AppColors.paper,
                enabledBorder: inputBorder,
                focusedBorder: OutlineInputBorder(
                  borderRadius: inputRadius,
                  borderSide: const BorderSide(
                    color: AppColors.greenDeep,
                    width: 2,
                  ),
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Text(
                      widget.emptyLabel,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: controller,
                    itemCount: results.length,
                    itemBuilder: (context, i) {
                      final item = results[i];
                      final selected = item == widget.value;
                      final subtitle = widget.subtitleBuilder?.call(item);
                      return ListTile(
                        selected: selected,
                        selectedColor: AppColors.ink,
                        selectedTileColor: AppColors.greenTint,
                        shape: RaqimRadii.squircle(RaqimRadii.r3),
                        title: Text(
                          widget.titleBuilder(item),
                          style: textTheme.bodyLarge?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: subtitle == null || subtitle.isEmpty
                            ? null
                            : Text(
                                subtitle,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                        trailing: selected
                            ? const Icon(
                                Icons.check_circle,
                                color: AppColors.greenDeep,
                              )
                            : const Icon(
                                Icons.chevron_left,
                                color: AppColors.textSecondary,
                              ),
                        onTap: () => Navigator.of(context).pop(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
