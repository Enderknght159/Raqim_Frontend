import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_radii.dart';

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
    final textTheme = Theme.of(context).textTheme;
    final hasText = _controller.text.isNotEmpty;
    // Documented exception: InputDecoration needs an InputBorder, so the
    // compact search field uses the identity mini-field radius r2 (22.4) on a
    // classic OutlineInputBorder rather than RoundedSuperellipseBorder.
    final radius = BorderRadius.circular(RaqimRadii.r2);
    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: AppColors.line2, width: 1.5),
    );

    return SizedBox(
      height: 44,
      child: TextField(
        controller: _controller,
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        cursorColor: AppColors.greenDeep,
        style: textTheme.bodyMedium?.copyWith(color: AppColors.ink),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          filled: true,
          fillColor: AppColors.paper,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 8,
          ),
          enabledBorder: border,
          disabledBorder: border,
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: const BorderSide(color: AppColors.greenDeep, width: 2),
          ),
          prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textSecondary),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 38,
            minHeight: 38,
          ),
          suffixIcon: hasText
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: Center(
                    child: InkWell(
                      onTap: widget.enabled ? _clear : null,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.soft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.clear,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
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
