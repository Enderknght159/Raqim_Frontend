import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:raqim/features/whatsapp/data/whatsapp_store.dart';
import 'package:raqim/features/whatsapp/domain/phone_normalizer.dart';
import 'package:raqim/features/whatsapp/domain/whatsapp_link_builder.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_colors.dart';
import 'package:raqim/features/whatsapp/presentation/whatsapp_strings.dart';
import 'package:url_launcher/url_launcher.dart';

abstract final class WhatsAppLauncher {
  static Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

class WhatsAppAction extends StatefulWidget {
  const WhatsAppAction({
    super.key,
    required this.phone,
    this.text,
    this.iconOnly = false,
    this.tooltip = 'محادثة واتساب',
    this.onLaunched,
    this.launcher,
    this.defaultCountryCode,
  });

  final String phone;
  final String? text;
  final bool iconOnly;
  final String tooltip;
  final ValueChanged<Uri>? onLaunched;
  final Future<bool> Function(Uri)? launcher;

  final String? defaultCountryCode;

  @override
  State<WhatsAppAction> createState() => _WhatsAppActionState();
}

class _WhatsAppActionState extends State<WhatsAppAction> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);

    final countryCode =
        widget.defaultCountryCode ?? await _loadDefaultCountryCode();
    if (!mounted) return;

    final normalized = PhoneNormalizer.normalize(
      widget.phone,
      defaultCountryCode: countryCode,
    );
    if (!normalized.isValid) {
      setState(() => _busy = false);
      _showMessage(WhatsAppStrings.invalidPhone(normalized.errorCode));
      return;
    }

    final text = widget.text;
    final uri = text == null
        ? WhatsAppLinkBuilder.chat(normalized.e164)
        : WhatsAppLinkBuilder.message(normalized.e164, text);

    bool opened;
    try {
      opened = await (widget.launcher ?? WhatsAppLauncher.open)(uri);
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    if (opened) {
      widget.onLaunched?.call(uri);
      return;
    }
    _showLaunchFailed(uri);
  }

  Future<String> _loadDefaultCountryCode() async {
    try {
      final settings = await WhatsAppStore.instance.loadSettings();
      final code = settings.defaultCountryCode.trim();
      return code.isEmpty ? '+963' : code;
    } catch (_) {
      return '+963';
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showLaunchFailed(Uri uri) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(WhatsAppStrings.launchFailed),
          action: SnackBarAction(
            label: WhatsAppStrings.copyLink,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: uri.toString()));
              if (!messenger.mounted) return;
              messenger.showSnackBar(
                const SnackBar(content: Text(WhatsAppStrings.linkCopied)),
              );
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.iconOnly) {
      return IconButton(
        onPressed: _busy ? null : _open,
        tooltip: widget.tooltip,
        iconSize: 20,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 36, height: 36),
        color: WhatsAppColors.dark,
        icon: const Icon(Icons.chat_bubble_outline),
      );
    }

    return TextButton.icon(
      onPressed: _busy ? null : _open,
      icon: const Icon(Icons.chat_bubble_outline, size: 18),
      label: const Text(WhatsAppStrings.whatsappLabel),
      style: TextButton.styleFrom(foregroundColor: WhatsAppColors.dark),
    );
  }
}
