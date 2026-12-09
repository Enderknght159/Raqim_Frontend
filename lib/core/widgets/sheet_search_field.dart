import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Compact 44px search input for bottom sheets: RTL-friendly, themed and with
/// a clear button when the field has text. Autofocus is off by default so it
/// never pushes a sheet's height or opens the keyboard on first paint.
class SheetSearchField extends StatefulWidget {
  const SheetSearchField({
    super.key,
    this.controller,
    this.onChanged,
    this.hint = 'ابحث',
    this.autofocus = false,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String hint;
  final bool autofocus;
  final bool enabled;

  @override
  State<SheetSearchField> createState() => _SheetSearchFieldState();
}

class _SheetSearchFieldState extends State<SheetSearchField> {
  TextEditingController? _internal;

  TextEditingController get _controller => widget.controller ?? _internal!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _internal = TextEditingController();
    _controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant SheetSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller?.removeListener(_onTextChanged);
    if (widget.controller == null) {
      _internal ??= TextEditingController();
    } else {
      _internal?.dispose();
      _internal = null;
    }
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _internal?.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final hasText = _controller.text.isNotEmpty;

    return SizedBox(
      height: 44,
      child: TextField(
        controller: _controller,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: tokens.textPrimary),
        decoration: InputDecoration(
          hintText: widget.hint,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          prefixIcon: const Icon(Icons.search, size: 20),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
          suffixIcon: hasText
              ? IconButton(
                  onPressed: widget.enabled ? _clear : null,
                  icon: const Icon(Icons.clear, size: 18),
                  tooltip: 'مسح البحث',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 38,
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
        ),
      ),
    );
  }
}
