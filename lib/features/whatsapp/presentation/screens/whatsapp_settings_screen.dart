import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/icons/raqim_icons.dart';
import 'package:raqim/core/theme/app_colors.dart';
import 'package:raqim/core/theme/raqim_radii.dart';
import 'package:raqim/core/theme/raqim_type.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/icon_tile.dart';
import 'package:raqim/core/widgets/number_stepper.dart';
import 'package:raqim/core/widgets/raqim_icon.dart';
import 'package:raqim/core/widgets/responsive_page.dart';
import 'package:raqim/core/widgets/section_header.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';

const EdgeInsetsDirectional _rowPadding = EdgeInsetsDirectional.only(
  start: 12,
  end: 8,
);

final TextStyle _rowTitleStyle = RaqimType.styleOf(
  RaqimType.bodySm,
  color: AppColors.textPrimary,
).copyWith(fontWeight: FontWeight.w700);

final TextStyle _rowSubtitleStyle = RaqimType.styleOf(
  RaqimType.caption,
  color: AppColors.textSecondary,
);

class WhatsAppSettingsScreen extends StatelessWidget {
  const WhatsAppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إعدادات واتساب'),
        actions: [
          TextButton(
            onPressed: () => context.push('/admin/whatsapp-log'),
            child: const Text('السجل'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: const _SettingsForm(),
    );
  }
}

class _SettingsForm extends StatefulWidget {
  const _SettingsForm();

  @override
  State<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<_SettingsForm> {
  final _countryCodeController = TextEditingController();

  WhatsAppSettings _settings = WhatsAppSettings.defaults;
  bool _loading = true;
  bool _saving = false;

  late bool _enabled;
  late bool _linksEnabled;
  late bool _allPhonesDefault;
  late bool _quietHoursEnabled;
  late int _maxAbsences;
  late String _quietStart;
  late String _quietEnd;

  @override
  void initState() {
    super.initState();
    _applySettings(WhatsAppSettings.defaults);
    _load();
  }

  @override
  void dispose() {
    _countryCodeController.dispose();
    super.dispose();
  }

  void _applySettings(WhatsAppSettings settings) {
    _settings = settings;
    _enabled = settings.enabled;
    _linksEnabled = settings.linksEnabled;
    _allPhonesDefault = settings.allPhonesDefault;
    _quietHoursEnabled = settings.quietHoursEnabled;
    _maxAbsences = settings.maxConsecutiveAbsences;
    _quietStart = settings.quietStart;
    _quietEnd = settings.quietEnd;
    _countryCodeController.text = settings.defaultCountryCode;
  }

  Future<void> _load() async {
    final settings = await WhatsAppStore.instance.loadSettings();
    if (!mounted) return;
    setState(() {
      _applySettings(settings);
      _loading = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final rawCode = _countryCodeController.text.trim();
    final code = rawCode.isEmpty
        ? '+963'
        : rawCode.startsWith('+')
        ? rawCode
        : '+$rawCode';
    if (!RegExp(r'^\+\d{1,4}$').hasMatch(code)) {
      _snack('رمز الدولة غير صحيح');
      return;
    }

    final next = _settings.copyWith(
      enabled: _enabled,
      linksEnabled: _linksEnabled,
      allPhonesDefault: _allPhonesDefault,
      primaryPhoneOnly: !_allPhonesDefault,
      defaultCountryCode: code,
      maxConsecutiveAbsences: _maxAbsences,
      quietHoursEnabled: _quietHoursEnabled,
      quietStart: _quietStart,
      quietEnd: _quietEnd,
    );

    setState(() => _saving = true);
    await WhatsAppStore.instance.saveSettings(next);
    if (!mounted) return;
    setState(() {
      _settings = next;
      _countryCodeController.text = code;
      _saving = false;
    });
    _snack('تم الحفظ');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickQuietTime({required bool start}) async {
    final current = _parseTime(start ? _quietStart : _quietEnd);
    final picked = await showTimePicker(context: context, initialTime: current);
    if (picked == null || !mounted) return;
    setState(() {
      final value = _formatTime(picked);
      if (start) {
        _quietStart = value;
      } else {
        _quietEnd = value;
      }
    });
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return ResponsivePage(
      maxWidth: 640,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'التفعيل',
            iconName: RaqimIcons.whatsapp,
            color: AppColors.greenDeep,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            borderColor: AppColors.line2,
            child: SwitchListTile(
              contentPadding: _rowPadding,
              horizontalTitleGap: 12,
              shape: RaqimRadii.squircle(RaqimRadii.lg),
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
              secondary: const IconTile(
                iconName: RaqimIcons.whatsapp,
                color: AppColors.greenDeep,
                size: 40,
                iconSize: 20,
              ),
              title: Text('تفعيل واتساب', style: _rowTitleStyle),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'الرسائل',
            iconName: RaqimIcons.chat,
            color: AppColors.teal,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            borderColor: AppColors.line2,
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: _rowPadding,
                  horizontalTitleGap: 12,
                  shape: RaqimRadii.squircle(RaqimRadii.lg),
                  value: _linksEnabled,
                  onChanged: (value) => setState(() => _linksEnabled = value),
                  secondary: const IconTile(
                    iconName: RaqimIcons.link,
                    color: AppColors.teal,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: Text('روابط الملخص', style: _rowTitleStyle),
                ),
                const Divider(height: 1, color: AppColors.borderStructural),
                SwitchListTile(
                  contentPadding: _rowPadding,
                  horizontalTitleGap: 12,
                  shape: RaqimRadii.squircle(RaqimRadii.lg),
                  value: _allPhonesDefault,
                  onChanged: (value) =>
                      setState(() => _allPhonesDefault = value),
                  secondary: const IconTile(
                    iconName: RaqimIcons.users,
                    color: AppColors.greenDeep,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: Text('كل الأرقام', style: _rowTitleStyle),
                  subtitle: Text('ولي الأمر والطالب', style: _rowSubtitleStyle),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'الغياب',
            iconName: RaqimIcons.clockAlert,
            color: AppColors.amber,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            borderColor: AppColors.line2,
            child: Padding(
              padding: const EdgeInsets.all(12),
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
                            Text('الغياب المتتالي', style: _rowTitleStyle),
                            const SizedBox(height: 2),
                            Text('0 = تعطيل', style: _rowSubtitleStyle),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  NumberStepper(
                    value: _maxAbsences,
                    min: 0,
                    max: 30,
                    editable: true,
                    color: AppColors.teal,
                    semanticLabel: 'عتبة الغياب المتتالي',
                    onChanged: (value) => setState(() => _maxAbsences = value),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'الأرقام',
            iconName: RaqimIcons.phone,
            color: AppColors.teal,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            borderColor: AppColors.line2,
            child: ListTile(
              contentPadding: const EdgeInsetsDirectional.only(
                start: 12,
                end: 12,
              ),
              horizontalTitleGap: 12,
              shape: RaqimRadii.squircle(RaqimRadii.lg),
              leading: const IconTile(
                iconName: RaqimIcons.phone,
                color: AppColors.teal,
                size: 40,
                iconSize: 20,
              ),
              title: Text('رمز الدولة', style: _rowTitleStyle),
              trailing: SizedBox(
                width: 96,
                child: TextField(
                  controller: _countryCodeController,
                  keyboardType: TextInputType.phone,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                  ],
                  decoration: const InputDecoration(
                    hintText: '+963',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'التوقيت',
            iconName: RaqimIcons.clock,
            color: AppColors.teal,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            borderColor: AppColors.line2,
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: _rowPadding,
                  horizontalTitleGap: 12,
                  shape: RaqimRadii.squircle(RaqimRadii.lg),
                  value: _quietHoursEnabled,
                  onChanged: (value) =>
                      setState(() => _quietHoursEnabled = value),
                  secondary: const IconTile(
                    iconName: RaqimIcons.bell,
                    color: AppColors.teal,
                    size: 40,
                    iconSize: 20,
                  ),
                  title: Text('ساعات الهدوء', style: _rowTitleStyle),
                ),
                if (_quietHoursEnabled) ...[
                  const Divider(height: 1, color: AppColors.borderStructural),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: _TimeButton(
                            label: 'من',
                            value: _quietStart,
                            onTap: () => _pickQuietTime(start: true),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: RaqimIcon(
                            RaqimIcons.arrowLeft,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                        ),
                        Expanded(
                          child: _TimeButton(
                            label: 'إلى',
                            value: _quietEnd,
                            onTap: () => _pickQuietTime(start: false),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      RaqimRadii.sm,
      side: const BorderSide(color: AppColors.line2),
    );
    return Material(
      color: AppColors.surfaceCard,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: RaqimType.styleOf(
                      RaqimType.caption,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    value,
                    textDirection: TextDirection.ltr,
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textPrimary,
                    ).copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: RaqimType.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
