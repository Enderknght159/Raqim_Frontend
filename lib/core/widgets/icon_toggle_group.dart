import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';
import '../theme/raqim_type.dart';

/// One option of an [IconToggleGroup].
class IconToggleOption<T> {
  const IconToggleOption({
    required this.value,
    required this.icon,
    required this.label,
    this.color,
  });

  final T value;
  final IconData icon;
  final String label;
  final Color? color;
}

/// Icon-only segmented choice: only the *selected* option shows its label
/// (flat squircles, [RaqimRadii.r2]). Used for record kinds
/// (حفظ/متون/معاملة), filters, etc.
///
/// Selection changes animate over [RaqimMotion.t2] (200 ms) and the selected
/// label swaps with the same duration; under [RaqimMotion.reduced] both switch
/// instantly with no animation controller.
class IconToggleGroup<T> extends StatelessWidget {
  const IconToggleGroup({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.dense = false,
  });

  final List<IconToggleOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final reduced = RaqimMotion.reduced(context);
    final label = Text(
      _selectedLabel,
      key: ValueKey(_selectedLabel),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: RaqimType.styleOf(RaqimType.bodySm, color: AppColors.teal),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _OptionChip<T>(
              option: options[i],
              selected: options[i].value == value,
              dense: dense,
              reduced: reduced,
              onTap: () => onChanged(options[i].value),
            ),
          ),
        ],
        if (options.isEmpty) const Spacer(),
        const SizedBox(width: 10),
        Expanded(
          child: reduced
              ? label
              : AnimatedSwitcher(
                  duration: RaqimMotion.duration(context, RaqimMotion.t2),
                  child: label,
                ),
        ),
      ],
    );
  }

  String get _selectedLabel {
    for (final o in options) {
      if (o.value == value) return o.label;
    }
    return 'لم يُحدد';
  }
}

class _OptionChip<T> extends StatelessWidget {
  const _OptionChip({
    required this.option,
    required this.selected,
    required this.dense,
    required this.reduced,
    required this.onTap,
  });

  final IconToggleOption<T> option;
  final bool selected;
  final bool dense;
  final bool reduced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = selected
        ? (option.color ?? AppColors.greenDeep)
        : AppColors.textSecondary;
    final border = selected ? AppColors.brandBorder : AppColors.line2;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: BorderSide(color: border, width: 1.5),
    );
    final decoration = ShapeDecoration(
      color: selected ? AppColors.greenTint : AppColors.paper,
      shape: shape,
    );
    final child = Icon(
      option.icon,
      size: dense ? RaqimType.iconMd : 22,
      color: content,
    );
    return InkWell(
      onTap: onTap,
      customBorder: shape,
      child: reduced
          ? Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(vertical: dense ? 8 : 12),
              decoration: decoration,
              child: child,
            )
          : AnimatedContainer(
              duration: RaqimMotion.duration(context, RaqimMotion.t2),
              curve: RaqimMotion.soft,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(vertical: dense ? 8 : 12),
              decoration: decoration,
              child: child,
            ),
    );
  }
}
