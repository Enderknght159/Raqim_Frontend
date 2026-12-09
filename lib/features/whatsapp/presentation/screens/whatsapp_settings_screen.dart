import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/number_stepper.dart';
import 'package:raqim/core/widgets/responsive_page.dart';
import 'package:raqim/core/widgets/section_header.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';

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
    final tokens = Theme.of(context).extension<AppTokens>()!;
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
            icon: Icons.power_settings_new_rounded,
            color: WhatsAppColors.green,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
              title: const Text('تفعيل واتساب'),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'الرسائل',
            icon: Icons.chat_bubble_outline_rounded,
            color: WhatsAppColors.dark,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  value: _linksEnabled,
                  onChanged: (value) => setState(() => _linksEnabled = value),
                  secondary: const Icon(Icons.link_rounded),
                  title: const Text('روابط الملخص'),
                ),
                Divider(height: 1, color: tokens.borderStructural),
                SwitchListTile(
                  value: _allPhonesDefault,
                  onChanged: (value) =>
                      setState(() => _allPhonesDefault = value),
                  secondary: const Icon(Icons.contacts_outlined),
                  title: const Text('كل الأرقام'),
                  subtitle: const Text('ولي الأمر والطالب'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'الغياب',
            icon: Icons.event_busy_outlined,
            color: WhatsAppColors.dark,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.repeat_rounded),
              title: const Text('الغياب المتتالي'),
              subtitle: const Text('0 = تعطيل'),
              trailing: SizedBox(
                width: 164,
                child: NumberStepper(
                  value: _maxAbsences,
                  min: 0,
                  max: 30,
                  editable: true,
                  color: WhatsAppColors.dark,
                  semanticLabel: 'عتبة الغياب المتتالي',
                  onChanged: (value) => setState(() => _maxAbsences = value),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(
            title: 'الأرقام',
            icon: Icons.dialpad_rounded,
            color: WhatsAppColors.dark,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.public_rounded),
              title: const Text('رمز الدولة'),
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
                    border: OutlineInputBorder(),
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
            icon: Icons.bedtime_outlined,
            color: WhatsAppColors.dark,
          ),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  value: _quietHoursEnabled,
                  onChanged: (value) =>
                      setState(() => _quietHoursEnabled = value),
                  secondary: const Icon(Icons.do_not_disturb_on_outlined),
                  title: const Text('ساعات الهدوء'),
                ),
                if (_quietHoursEnabled) ...[
                  Divider(height: 1, color: tokens.borderStructural),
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
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.arrow_left_rounded,
                            size: 18,
                            color: tokens.textMuted,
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
            icon: Icons.save_outlined,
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
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
          border: Border.all(color: tokens.borderInteractive),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: tokens.textMuted),
            ),
            const SizedBox(width: 6),
            Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
