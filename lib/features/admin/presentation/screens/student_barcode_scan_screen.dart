import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_character.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_reveal.dart';

/// Full-screen barcode scan that pops with the raw scanned value (used by
/// [StudentPickerField] and other student lookups). Falls back to manual
/// typing when the camera is unavailable.
///
/// Prototype `d4-scan` («تسجيل الحضور — المسح»): 224 deep-green cover with the
/// scan badge, headline and camera hint, the floating bar (back + «كشك» pill)
/// and a sheet holding the scan stage and manual barcode entry. The prototype
/// empty-state character (`think`, 84, bob, «لا نتائج») fills the stage when
/// the camera cannot start.
class StudentBarcodeScanScreen extends StatefulWidget {
  const StudentBarcodeScanScreen({super.key});

  @override
  State<StudentBarcodeScanScreen> createState() =>
      _StudentBarcodeScanScreenState();
}

class _StudentBarcodeScanScreenState extends State<StudentBarcodeScanScreen> {
  /// Prototype `.scan-stage` height.
  static const double _stageHeight = 238;

  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _manual = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    _manual.dispose();
    super.dispose();
  }

  void _submit(String code) {
    final value = code.trim();
    if (value.isEmpty || _busy || !mounted) return;
    _busy = true;
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return RaqimCoverScaffold(
      coverHeight: 224,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'تسجيل الحضور',
      subtitle: 'مسح باركود الطالب',
      actions: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.push('/admin/sync-kiosk'),
          child: const RaqimBarPill(label: 'كشك', iconName: RaqimIcons.kiosk),
        ),
      ],
      cover: const _ScanCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverList.list(
          children: [
            RaqimReveal(index: 0, child: _scanStage()),
            const SizedBox(height: 8),
            Text(
              'وجّه الكاميرا نحو باركود الطالب · frq-xxx',
              textAlign: TextAlign.center,
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 12),
            RaqimReveal(index: 1, child: _manualCard()),
            const SizedBox(height: 8),
          ],
        ),
      ],
    );
  }

  /// Prototype `.scan-stage`: 238 tall, squircle 36.4, ink fill. The live
  /// camera fills it; when it cannot start the empty state takes over.
  Widget _scanStage() {
    return SizedBox(
      height: _stageHeight,
      child: Material(
        color: AppColors.textPrimary,
        shape: RaqimRadii.squircle(36.4),
        clipBehavior: Clip.antiAlias,
        child: MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final barcode = capture.barcodes.firstOrNull;
            final value = barcode?.rawValue;
            if (value != null) _submit(value);
          },
          errorBuilder: (context, error) => const _ScanEmptyState(),
        ),
      ),
    );
  }

  Widget _manualCard() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _manual,
            autofocus: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'الباركود',
              hintText: 'frq-532',
              prefixIcon: Icon(Icons.qr_code),
            ),
            onSubmitted: _submit,
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'استخدام الباركود',
            icon: Icons.check,
            onPressed: () => _submit(_manual.text),
          ),
        ],
      ),
    );
  }
}

/// Cover content for `d4-scan` (224, deep green, no character): scan badge,
/// headline and the camera hint.
class _ScanCover extends StatelessWidget {
  const _ScanCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topInset + kRaqimCoverTopGap, 18, 30),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            RaqimCoverBadge(
              iconName: RaqimIcons.scan,
              label: 'مسح الباركود + بحث يدوي',
            ),
            SizedBox(height: 8),
            RaqimCoverTitle(
              text: 'سجّل الحضور بسرعة',
              large: true,
              maxLines: 1,
            ),
            RaqimCoverSub(
              text: 'وجّه الكاميرا نحو باركود الطالب — يُسجَّل الوقت تلقائيًا.',
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

/// Camera fallback inside the scan stage (prototype `pa-empty` in `d4-scan`):
/// the thinking character `char('think', 'bob', { w: 84, alt: 'لا نتائج' })`
/// with the existing camera-unavailable message.
class _ScanEmptyState extends StatelessWidget {
  const _ScanEmptyState();

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ColoredBox(
        color: AppColors.surfacePage,
        child: Center(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const RaqimCharacter(
                  pose: RaqimPose.think,
                  size: 84,
                  motion: RaqimCharacterMotion.bob,
                  semanticLabel: 'لا نتائج',
                ),
                const SizedBox(height: 4),
                Text(
                  'الكاميرا غير متاحة — أدخل الباركود يدويًا',
                  textAlign: TextAlign.center,
                  style: RaqimType.styleOf(
                    RaqimType.title,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
