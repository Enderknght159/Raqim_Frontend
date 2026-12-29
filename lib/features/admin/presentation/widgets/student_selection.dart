import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/admin_models.dart';

/// Selection state shared by the student, session and course lists.
///
/// Semantics:
/// * Selection is keyed by student id, so it **survives filtering**: hiding a
///   selected row (team/year/barcode/search) keeps it selected.
/// * [selectAllVisible] adds only the rows the caller passes — i.e. the
///   visible filtered rows — and never clears hidden selections.
/// * [pruneTo] is the explicit opt-in for callers that want to drop hidden
///   selections (e.g. before an export); it exits selection mode when nothing
///   remains.
class StudentSelectionController extends ChangeNotifier {
  bool _active = false;
  final Map<int, AdminStudentRow> _rows = {};
  final Set<int> _visible = {};
  int _revision = 0;

  bool get active => _active;
  int get count => _rows.length;
  int get revision => _revision;

  Set<int> get ids => Set.unmodifiable(_rows.keys);
  List<AdminStudentRow> get selectedRows => List.unmodifiable(_rows.values);
  Set<int> get visibleIds => Set.unmodifiable(_visible);

  bool contains(int id) => _rows.containsKey(id);

  /// True when every currently visible row is selected.
  bool get allVisibleSelected =>
      _visible.isNotEmpty && _visible.every(_rows.containsKey);

  /// Enters selection mode with a single row (long-press entry point).
  void begin(int id, AdminStudentRow row) {
    _active = true;
    _rows
      ..clear()
      ..[id] = row;
    _bump();
  }

  void toggle(int id, AdminStudentRow row) {
    if (_rows.remove(id) == null) _rows[id] = row;
    _bump();
  }

  void select(int id, AdminStudentRow row) {
    _rows[id] = row;
    _bump();
  }

  void deselect(int id) {
    if (_rows.remove(id) != null) _bump();
  }

  /// Selects every given (visible) row, keeping hidden selections intact.
  void selectAllVisible(Iterable<AdminStudentRow> visible) {
    for (final row in visible) {
      _rows[row.id] = row;
      _visible.add(row.id);
    }
    _bump();
  }

  /// Plan-compatible alias for [selectAllVisible].
  void selectAll(Iterable<AdminStudentRow> visible) =>
      selectAllVisible(visible);

  /// Deselects only the given (visible) rows.
  void deselectVisible(Iterable<int> visible) {
    for (final id in visible) {
      _rows.remove(id);
    }
    _bump();
  }

  /// Records the current visible subset without touching selections.
  void syncVisible(Iterable<int> visible) {
    _visible
      ..clear()
      ..addAll(visible);
    _bump();
  }

  /// Keeps only ids present in [visible]. Exits selection mode if none remain.
  void pruneTo(Iterable<int> visible) {
    final keep = visible.toSet();
    _visible
      ..clear()
      ..addAll(keep);
    _rows.removeWhere((id, _) => !keep.contains(id));
    if (_active && _rows.isEmpty) _active = false;
    _bump();
  }

  /// Empties the selection but stays in selection mode.
  void clear() {
    _rows.clear();
    _bump();
  }

  /// Leaves selection mode.
  void end() {
    _active = false;
    _rows.clear();
    _visible.clear();
    _bump();
  }

  void _bump() {
    _revision++;
    notifyListeners();
  }
}

/// Inherited access to the controller for nested tiles.
class StudentSelectionScope
    extends InheritedNotifier<StudentSelectionController> {
  const StudentSelectionScope({
    super.key,
    required StudentSelectionController controller,
    required super.child,
  }) : super(notifier: controller);

  static StudentSelectionController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<StudentSelectionScope>();
    assert(scope != null, 'No StudentSelectionScope above this context');
    return scope!.notifier!;
  }

  static StudentSelectionController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<StudentSelectionScope>()
      ?.notifier;
}

/// Contextual header shown while selecting: close · «N محدد» · select all.
class StudentSelectionHeader extends StatelessWidget {
  const StudentSelectionHeader({
    super.key,
    required this.controller,
    required this.visible,
    this.onClose,
  });

  final StudentSelectionController controller;

  /// Rows currently rendered by the list; select-all is scoped to them.
  final List<AdminStudentRow> visible;
  final VoidCallback? onClose;

  static const closeKey = Key('student-selection-close');
  static const countKey = Key('student-selection-count');
  static const selectAllKey = Key('student-selection-all');

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.active) return const SizedBox.shrink();
        final all =
            visible.isNotEmpty &&
            visible.every((row) => controller.contains(row.id));
        void toggleAll() {
          if (all) {
            controller.deselectVisible(visible.map((row) => row.id));
          } else {
            controller.selectAllVisible(visible);
          }
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 360;
            return Container(
              color: tokens.brandTint,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  _HeaderAction(
                    key: closeKey,
                    icon: Icons.close,
                    tooltip: 'إنهاء التحديد',
                    onTap: () {
                      controller.end();
                      onClose?.call();
                    },
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text(
                      '${controller.count} محدد',
                      key: countKey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.brandText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (visible.isNotEmpty)
                    if (compact)
                      _HeaderAction(
                        key: selectAllKey,
                        icon: all ? Icons.deselect : Icons.select_all,
                        tooltip: all ? 'إلغاء التحديد' : 'تحديد الكل',
                        onTap: toggleAll,
                      )
                    else
                      TextButton(
                        key: selectAllKey,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: toggleAll,
                        child: Text(
                          all
                              ? 'إلغاء التحديد'
                              : 'تحديد الكل (${visible.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: tokens.brandText),
                        ),
                      ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// 40×40 icon action used by the compact header.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: tokens.brandText),
        ),
      ),
    );
  }
}
