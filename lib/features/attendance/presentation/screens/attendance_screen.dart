import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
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
    return const RaqimCoverScaffold(
      coverHeight: 224,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'تسجيل الحضور',
      subtitle: 'الحضور',
      cover: _ScanCover(),
      slivers: [
        SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    size: 56,
                    color: AppColors.tealLight,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'الحضور — قريباً',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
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

/// `d4-scan` cover: scan badge, title and camera hint.
class _ScanCover extends StatelessWidget {
  const _ScanCover();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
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
                  RaqimCoverTitle(text: 'سجّل الحضور بسرعة'),
                  RaqimCoverSub(
                    text: 'وجّه الكاميرا نحو باركود الطالب — يُسجَّل الوقت تلقائيًا.',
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
