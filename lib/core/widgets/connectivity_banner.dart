import 'package:flutter/material.dart';

import '../network/connectivity_status.dart';
import '../theme/app_colors.dart';
import '../theme/raqim_motion.dart';
import '../theme/raqim_radii.dart';

/// Shows a thin banner when the app is offline and serving cached reads.
///
/// The offline state itself is hysteresis-driven in [ConnectivityStatus], so
/// the banner only appears after the outage is sustained; the animations here
/// just avoid a hard layout jump when it shows/hides.
class ConnectivityBanner extends StatelessWidget {
  const ConnectivityBanner({super.key, this.status});

  /// Vertical gap kept between the offline banner and the content below it.
  ///
  /// The banner is mounted as the first sliver of the cover sheet, which has
  /// no inter-sliver spacing; the gap lives inside the offline branch so it
  /// collapses to zero (no reserved hole) while the app is online.
  static const double gap = 12.0;

  /// Optional status override for tests; defaults to the app-wide instance.
  final ConnectivityStatus? status;

  @override
  Widget build(BuildContext context) {
    final connectivity = status ?? ConnectivityStatus.instance;
    final sizeDuration = RaqimMotion.duration(context, RaqimMotion.t2);
    final switchDuration = RaqimMotion.duration(context, RaqimMotion.t2);
    return ValueListenableBuilder<bool>(
      valueListenable: connectivity.online,
      builder: (context, online, _) {
        return AnimatedSize(
          duration: sizeDuration,
          curve: RaqimMotion.out,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
            duration: switchDuration,
            switchInCurve: RaqimMotion.out,
            switchOutCurve: RaqimMotion.inCurve,
            child: online
                ? const SizedBox.shrink(key: ValueKey<String>('online'))
                : Padding(
                    padding: const EdgeInsets.only(bottom: gap),
                    child: Container(
                      key: const ValueKey<String>('offline'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: ShapeDecoration(
                        color: AppColors.amberTint,
                        shape: RaqimRadii.squircle(
                          RaqimRadii.r1,
                          side: const BorderSide(
                            color: AppColors.amber,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.cloud_off_outlined,
                            size: 16,
                            color: AppColors.rewardText,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'وضع عدم الاتصال — تُعرض بيانات مخزنة للقراءة فقط',
                              maxLines: 2,
                              softWrap: true,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: AppColors.rewardText,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}
