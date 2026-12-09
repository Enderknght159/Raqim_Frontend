import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:raqim/core/theme/app_theme.dart';
import 'package:raqim/core/widgets/adaptive_sheet.dart';
import 'package:raqim/core/widgets/app_button.dart';
import 'package:raqim/core/widgets/app_card.dart';
import 'package:raqim/core/widgets/number_stepper.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_models.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';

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
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: WhatsAppColors.tint,
                    borderRadius: BorderRadius.circular(tokens.radiusSmall),
                    border: Border.all(color: WhatsAppColors.border),
                  ),
                  child: const Icon(
                    Icons.tune,
                    size: 18,
                    color: WhatsAppColors.dark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'إعدادات الإرسال',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w800,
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
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SwitchRow(
                      icon: Icons.link,
                      label: 'روابط الملخص',
                      value: _linksEnabled,
                      onChanged: (value) =>
                          setState(() => _linksEnabled = value),
                    ),
                    Divider(height: 1, color: tokens.borderStructural),
                    _SwitchRow(
                      icon: Icons.phone_iphone,
                      label: 'كل الأرقام',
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
                  prefixIcon: const Icon(Icons.dialpad, size: 20),
                  border: const OutlineInputBorder(),
                  isDense: true,
                  errorText: _error.isEmpty ? null : _error,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Icon(
                    Icons.repeat,
                    size: 18,
                    color: WhatsAppColors.dark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'غياب متتالٍ',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  NumberStepper(
                    value: _threshold,
                    min: 0,
                    max: 30,
                    editable: true,
                    label: 'غياب',
                    semanticLabel: 'عتبة الغياب المتتالي',
                    color: WhatsAppColors.dark,
                    onChanged: (value) =>
                        setState(() => _threshold = value.clamp(0, 30)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'حفظ',
                icon: Icons.check,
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
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      secondary: Icon(icon, size: 20, color: tokens.textSecondary),
      title: Text(label),
    );
  }
}
