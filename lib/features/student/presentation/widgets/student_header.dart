import 'package:flutter/material.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../domain/models/student_models.dart';

/// Student header used on the profile (B5): flat identity card with avatar
/// placeholder, name, id, mosque name and relative "آخر ظهور".
class StudentHeader extends StatelessWidget {
  const StudentHeader({super.key, required this.profile, this.mosqueName});

  final StudentProfileModel profile;

  /// Mosque (tenant) name shown under the student's identity.
  final String? mosqueName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: AppColors.greenTint,
        shape: RaqimRadii.squircle(RaqimRadii.r5),
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.greenDeep,
              shape: RaqimRadii.squircle(RaqimRadii.pill),
            ),
            child: RaqimIcon(
              RaqimIcons.user,
              size: 32,
              color: RaqimSurface.greenDeep.on,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: RaqimType.styleOf(
                    RaqimType.h2,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '#${profile.barcode}',
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: AppColors.textSecondary,
                  ).copyWith(fontFeatures: RaqimType.tabularFigures),
                ),
                if (mosqueName != null && mosqueName!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const RaqimIcon(
                        RaqimIcons.mosque,
                        size: 16,
                        color: AppColors.teal,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          mosqueName!,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: AppColors.teal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (profile.lastSeenAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'آخر ظهور: ${_relative(profile.lastSeenAt!)}',
                    style: RaqimType.styleOf(
                      RaqimType.bodySm,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _relative(DateTime when) {
    final diff = DateTime.now().difference(when);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inHours < 1) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inDays < 1) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays < 30) return 'منذ ${diff.inDays} يوم';
    return 'منذ ${(diff.inDays / 30).round()} شهر';
  }
}
