import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../features/auth/presentation/cubits/auth_cubit.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/raqim_contrast.dart';
import '../core/theme/raqim_motion.dart';
import '../core/theme/raqim_radii.dart';
import '../core/theme/raqim_type.dart';
import '../core/widgets/raqim_character.dart';
import '../core/widgets/raqim_icon.dart';
import '../core/icons/raqim_icons.dart';

/// Splash shown while the session is being restored on startup.
///
/// Identity «و»: flat deep-green board, white logo in the top corner, the
/// welcoming character + «رقيم» in the centre, a calm three-dot loader and the
/// secure-boot pill. Session restoration logic is unchanged.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthCubit>().restoreSession();
    });
    final white = RaqimSurface.greenDeep.on;
    return Scaffold(
      backgroundColor: AppColors.greenDeep,
      body: SafeArea(
        child: Stack(
          children: [
            PositionedDirectional(
              top: 14,
              end: 20,
              child: SvgPicture.asset(
                'assets/logo/Raqim_Character_White.svg',
                width: 76,
                height: 76,
                semanticsLabel: 'شعار رقيم',
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 96,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RaqimCharacter(pose: RaqimPose.waveHi, size: 160),
                    const SizedBox(height: 10),
                    Text(
                      'رقيم',
                      style: RaqimType.styleOf(
                        RaqimType.display,
                        color: white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'منصة إدارة الحلقات والمدارس القرآنية',
                      textAlign: TextAlign.center,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: white,
                      ),
                    ),
                    const SizedBox(height: 22),
                    const _SplashDots(),
                  ],
                ),
              ),
            ),
            PositionedDirectional(
              start: 16,
              end: 16,
              bottom: 18,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.paper,
                    shape: RaqimRadii.squircle(RaqimRadii.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RaqimIcon(
                        RaqimIcons.shieldCheck,
                        size: 15,
                        color: AppColors.greenDeep,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'الإقلاع الآمن · استعادة الجلسة',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: AppColors.greenDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three calm white dots on the green board. Static under reduced motion.
class _SplashDots extends StatefulWidget {
  const _SplashDots();

  @override
  State<_SplashDots> createState() => _SplashDotsState();
}

class _SplashDotsState extends State<_SplashDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = RaqimMotion.reduced(context);
    final dot = RaqimSurface.greenDeep.on;
    return Semantics(
      label: 'جارٍ التجهيز',
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Transform.translate(
                    offset: Offset(
                      0,
                      reduce
                          ? 0
                          : -5 *
                                math.sin(
                                  (_controller.value + i / 3) *
                                      math.pi *
                                      2,
                                ),
                    ),
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: dot.withValues(
                          alpha: reduce
                              ? 0.85
                              : 0.55 +
                                    0.45 *
                                        (0.5 +
                                            0.5 *
                                                math.cos(
                                                  (_controller.value + i / 3) *
                                                      math.pi *
                                                      2,
                                                )),
                        ),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
