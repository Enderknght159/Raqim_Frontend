import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/adaptive_sheet.dart';

/// Single-choice sort sheet shared by students, sessions and courses.
///
/// Returns the chosen value, or `null` when dismissed. The current option is
/// marked with a brand check; labels are right-aligned (RTL).
Future<T?> showSortSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label, IconData icon})> options,
  required T selected,
}) {
  return showAppSheet<T>(
    context: context,
    maxWidth: 480,
    builder: (sheetContext) =>
        _SortSheet<T>(title: title, options: options, selected: selected),
  );
}

class _SortSheet<T> extends StatelessWidget {
  const _SortSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  final String title;
  final List<({T value, String label, IconData icon})> options;
  final T selected;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('sort-sheet-close'),
                    tooltip: 'إغلاق',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < options.length; i++)
                      ListTile(
                        key: Key('sort-option-$i'),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            tokens.radiusSmall,
                          ),
                        ),
                        leading: Icon(
                          options[i].icon,
                          size: 20,
                          color: tokens.textSecondary,
                        ),
                        title: Text(options[i].label),
                        trailing: options[i].value == selected
                            ? Icon(
                                Icons.check_circle,
                                size: 20,
                                color: tokens.brand,
                              )
                            : null,
                        onTap: () =>
                            Navigator.of(context).pop(options[i].value),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
