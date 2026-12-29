import 'package:flutter/widgets.dart';

/// Marks whether the enclosing root shell already hosts the floating identity
/// dock as a persistent overlay above the page.
///
/// On compact windows the admin/student/teacher shells wrap root-tab routes in
/// `RaqimDockHost(hosted: true)` and paint a single `RaqimDock` above the
/// page, so the dock (and its sliding green indicator) survives tab changes.
/// Root screens read [isHosted] to drop their own local dock and only reserve
/// the bottom dock lane (`RaqimCoverScaffold.reserveDock`).
///
/// Standalone mounts (widget tests, direct screen routes outside a shell) do
/// not provide this widget, so [isHosted] defaults to `false` and every screen
/// keeps rendering its own role dock exactly as before.
class RaqimDockHost extends InheritedWidget {
  const RaqimDockHost({super.key, required this.hosted, required super.child});

  /// True when an ancestor shell paints the persistent dock overlay.
  final bool hosted;

  /// Whether an ancestor shell hosts the dock (defaults to `false`).
  static bool isHosted(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RaqimDockHost>()?.hosted ??
      false;

  @override
  bool updateShouldNotify(RaqimDockHost oldWidget) =>
      hosted != oldWidget.hosted;
}
