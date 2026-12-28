import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/number_stepper.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';

Future<WhatsAppSettings?> showWhatsAppSendSettingsSheet(
  BuildContext context, {
  WhatsAppSettings? initial,
}) {
  return showAppSheet<WhatsAppSettings>(
    context: context,
    maxWidth: 460,
    builder: (sheetContext) => _SendSettingsSheet(initial: initial),
  );
}

class _SendSettingsSheet extends StatefulWidget {
  const _SendSettingsSheet({this.initial});

  final WhatsAppSettings? initial;

  @override
  State<_SendSettingsSheet> createState() => _SendSettingsSheetState();
}

class _SendSettingsSheetState extends State<_SendSettingsSheet> {
  final _code = TextEditingController();

  WhatsAppSettings _settings = WhatsAppSettings.defaults;
  late bool _linksEnabled;
  late bool _allPhones;
  late int _threshold;
  bool _loading = false;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) {
      _loading = true;
      _load();
    } else {
      _apply(initial);
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _apply(WhatsAppSettings settings) {
    _settings = settings;
    _linksEnabled = settings.linksEnabled;
    _allPhones = settings.allPhonesDefault;
    _threshold = settings.maxConsecutiveAbsences.clamp(0, 30);
    _code.text = settings.defaultCountryCode;
  }

  Future<void> _load() async {
    final settings = await WhatsAppStore.instance.loadSettings();
    if (!mounted) return;
    setState(() {
      _apply(settings);
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final raw = _code.text.trim().replaceAll(' ', '');
    final code = raw.isEmpty
        ? ''
        : raw.startsWith('+')
        ? raw
        : '+$raw';
    if (!RegExp(r'^\+\d{1,4}$').hasMatch(code)) {
      setState(() => _error = 'رمز غير صحيح');
      return;
    }

    final next = _settings.copyWith(
      defaultCountryCode: code,
      linksEnabled: _linksEnabled,
      allPhonesDefault: _allPhones,
      primaryPhoneOnly: !_allPhones,
      maxConsecutiveAbsences: _threshold,
    );

    setState(() {
      _saving = true;
      _error = '';
    });
    await WhatsAppStore.instance.saveSettings(next);
    if (!mounted) return;
    Navigator.of(context).pop(next);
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
                    'إعدادات الإرسال',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RaqimType.styleOf(
                      RaqimType.h3,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'إغلاق',
                ),
              ],
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              const SizedBox(height: 8),
              AppCard(
                padding: EdgeInsets.zero,
                borderColor: AppColors.line2,
                child: Column(
                  children: [
                    _SwitchRow(
                      iconName: RaqimIcons.link,
                      label: 'روابط الملخص',
                      subtitle: 'رابط /g/:token صالح 14 يومًا لكل طالب',
                      value: _linksEnabled,
                      onChanged: (value) =>
                          setState(() => _linksEnabled = value),
                    ),
                    const Divider(
                      height: 1,
                      color: AppColors.borderStructural,
                    ),
                    _SwitchRow(
                      iconName: RaqimIcons.phone,
                      label: 'كل الأرقام',
                      subtitle:
                          'إرسال إلى ولي الأمر والطالب — أطفئه لرقم ولي الأمر فقط',
                      value: _allPhones,
                      onChanged: (value) => setState(() => _allPhones = value),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _code,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                ],
                onChanged: (_) {
                  if (_error.isNotEmpty) setState(() => _error = '');
                },
                decoration: InputDecoration(
                  labelText: 'رمز الدولة',
                  hintText: '+963',
                  prefixIcon: const Icon(Icons.flag_outlined, size: 20),
                  isDense: true,
                  errorText: _error.isEmpty ? null : _error,
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(12),
                borderColor: AppColors.line2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const IconTile(
                          iconName: RaqimIcons.clockAlert,
                          color: AppColors.amber,
                          size: 40,
                          iconSize: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'غياب متتالٍ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RaqimType.styleOf(
                                  RaqimType.body,
                                  color: tokens.textPrimary,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '0 = تعطيل',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RaqimType.styleOf(
                                  RaqimType.caption,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    NumberStepper(
                      value: _threshold,
                      min: 0,
                      max: 30,
                      editable: true,
                      label: 'غياب',
                      semanticLabel: 'عتبة الغياب المتتالي',
                      color: AppColors.teal,
                      onChanged: (value) =>
                          setState(() => _threshold = value.clamp(0, 30)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'حفظ',
                iconName: RaqimIcons.save,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.iconName,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String iconName;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 8),
      horizontalTitleGap: 12,
      shape: RaqimRadii.squircle(RaqimRadii.lg),
      secondary: IconTile(
        iconName: iconName,
        color: AppColors.teal,
        size: 40,
        iconSize: 20,
      ),
      title: Text(
        label,
        style: RaqimType.styleOf(
          RaqimType.body,
          color: tokens.textPrimary,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: RaqimType.styleOf(
                RaqimType.caption,
                color: tokens.textSecondary,
              ),
            ),
    );
  }
}
