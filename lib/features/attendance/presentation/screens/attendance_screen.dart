import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';

/// Scan / manual attendance screen (kiosk-style). Placeholder until built;
/// shares the `d4-scan` cover frame with [SessionAttendanceScreen].
class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RaqimCoverScaffold(
      coverHeight: 266,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'تسجيل الحضور',
      subtitle: 'الحضور',
      cover: const _ScanCover(),
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.qr_code_scanner,
                    size: 56,
                    color: AppColors.tealLight,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'الحضور — قريباً',
                    textAlign: TextAlign.center,
                    style: RaqimType.styleOf(
                      RaqimType.title,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `d4-scan` cover: headline and one meta line.
class _ScanCover extends StatelessWidget {
  const _ScanCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              topInset + kRaqimCoverTopGap,
              18,
              30,
            ),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  RaqimCoverTitle(text: 'سجّل الحضور بسرعة', large: true),
                  RaqimCoverSub(text: 'مسح الباركود + بحث يدوي'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
