import 'package:flutter/material.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/status_badge.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_message_options.dart';

Future<WhatsAppMessageOptions?> showWhatsAppMessageOptionsSheet(
  BuildContext context, {
  required WhatsAppMessageScope scope,
  required WhatsAppMessageOptions initial,
}) {
  return showAppSheet<WhatsAppMessageOptions>(
    context: context,
    maxWidth: 560,
    builder: (_) =>
        _WhatsAppMessageOptionsSheet(scope: scope, initial: initial),
  );
}

class _WhatsAppMessageOptionsSheet extends StatefulWidget {
  const _WhatsAppMessageOptionsSheet({
    required this.scope,
    required this.initial,
  });

  final WhatsAppMessageScope scope;
  final WhatsAppMessageOptions initial;

  @override
  State<_WhatsAppMessageOptionsSheet> createState() =>
      _WhatsAppMessageOptionsSheetState();
}

class _WhatsAppMessageOptionsSheetState
    extends State<_WhatsAppMessageOptionsSheet> {
  late WhatsAppMessageOptions _options = widget.initial;

  bool get _isSession => widget.scope == WhatsAppMessageScope.session;

  void _apply() {
    final result = _options.points
        ? _options
        : _options.copyWith(pointsBreakdown: false);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const IconTile(
                  iconName: RaqimIcons.sliders,
                  color: AppColors.teal,
                  size: 40,
                  iconSize: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'محتوى الرسالة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.h3,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _ScopeChip(isSession: _isSession),
              ],
            ),
            const SizedBox(height: 14),
            ..._rows(),
            const SizedBox(height: 16),
            AppButton(
              label: 'تطبيق',
              iconName: RaqimIcons.check,
              onPressed: _apply,
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _rows() {
    return [
      _ChecklistRow(
        icon: Icons.how_to_reg_outlined,
        label: 'الحضور والغياب',
        value: _options.attendance,
        onChanged: (value) =>
            setState(() => _options = _options.copyWith(attendance: value)),
      ),
      if (_isSession)
        _ChecklistRow(
          icon: Icons.repeat_rounded,
          label: 'الغياب المتتالي',
          value: _options.absenceStreak,
          onChanged: (value) => setState(
            () => _options = _options.copyWith(absenceStreak: value),
          ),
        ),
      _ChecklistRow(
        icon: Icons.menu_book_outlined,
        label: _isSession ? 'التسميع' : 'الصفحات',
        value: _options.quran,
        onChanged: (value) =>
            setState(() => _options = _options.copyWith(quran: value)),
      ),
      if (!_isSession) ...[
        _ChecklistRow(
          icon: Icons.star_outline_rounded,
          label: 'النقاط',
          value: _options.points,
          onChanged: (value) =>
              setState(() => _options = _options.copyWith(points: value)),
        ),
        _ChecklistRow(
          icon: Icons.bar_chart_rounded,
          label: 'تفصيل النقاط',
          hint: _options.points ? null : 'يتطلب النقاط',
          value: _options.pointsBreakdown,
          enabled: _options.points,
          onChanged: (value) => setState(
            () => _options = _options.copyWith(pointsBreakdown: value),
          ),
        ),
      ],
      _ChecklistRow(
        icon: Icons.auto_stories_outlined,
        label: 'المتون',
        value: _options.matn,
        onChanged: (value) =>
            setState(() => _options = _options.copyWith(matn: value)),
      ),
      if (_isSession)
        _ChecklistRow(
          icon: Icons.star_outline_rounded,
          label: 'النقاط',
          value: _options.points,
          onChanged: (value) =>
              setState(() => _options = _options.copyWith(points: value)),
        ),
      if (!_isSession) ...[
        _ChecklistRow(
          icon: Icons.quiz_outlined,
          label: 'الاختبارات',
          value: _options.exams,
          onChanged: (value) =>
              setState(() => _options = _options.copyWith(exams: value)),
        ),
        _ChecklistRow(
          icon: Icons.workspace_premium_outlined,
          label: 'الشهادات',
          value: _options.certificates,
          onChanged: (value) =>
              setState(() => _options = _options.copyWith(certificates: value)),
        ),
      ],
      _ChecklistRow(
        icon: Icons.link_rounded,
        label: 'الرابط',
        value: _options.link,
        onChanged: (value) =>
            setState(() => _options = _options.copyWith(link: value)),
      ),
      _ChecklistRow(
        icon: Icons.notes_rounded,
        label: 'التذييل',
        value: _options.footer,
        onChanged: (value) =>
            setState(() => _options = _options.copyWith(footer: value)),
      ),
    ];
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({required this.isSession});

  final bool isSession;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(
      label: isSession ? 'الجلسة' : 'الدورة',
      color: AppColors.teal,
      tone: StatusBadgeTone.teal,
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final active = value && enabled;
    final foreground = enabled ? tokens.textPrimary : tokens.textMuted;
    final shape = RaqimRadii.squircle(
      RaqimRadii.r2,
      side: BorderSide(
        color: active ? AppColors.brandBorder : tokens.borderStructural,
        width: 1.2,
      ),
    );
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: active ? AppColors.greenTint : tokens.surfaceSubtle,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: shape,
            onTap: enabled ? () => onChanged(!value) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 19,
                      color: active ? AppColors.greenDeep : tokens.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodySm,
                          color: foreground,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (hint != null) ...[
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(
                          hint!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: tokens.textMuted,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(
                      value
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: active ? AppColors.greenDeep : tokens.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
