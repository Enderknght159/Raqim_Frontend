import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/numeral_utils.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_grow.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_logo.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../shared/permissions.dart';

/// E16 — Sync + kiosk (prototype `s7-sync` + `s8-kiosk`).
///
/// `s7-sync`: deep-green cover (coverH 242, no character), offline/online
/// status card, local change queue (accepted · pending · rejected with a
/// reason), «زامن الآن» with growth bar, and the kiosk setup card
/// (attendance / points).
///
/// `s8-kiosk`: full-bleed ink-teal locked screen (coverH 0) with a ticking
/// clock, scan stage, attendance/points counter, last scanned list, a demo
/// scan button and a supervisor PIN unlock (4821 for the trial).
class AdminSyncKioskScreen extends StatefulWidget {
  const AdminSyncKioskScreen({super.key});

  @override
  State<AdminSyncKioskScreen> createState() => _AdminSyncKioskScreenState();
}

class _AdminSyncKioskScreenState extends State<AdminSyncKioskScreen> {
  bool _online = true;
  bool _syncing = false;
  int _syncPulse = 0;
  String _kioskMode = 'attendance';
  bool _kioskActive = false;

  Timer? _syncTimer;
  final List<_SyncItem> _items = _initialSyncItems();
  final List<_KioskStudent> _roster = _demoRoster();

  int get _pendingCount =>
      _items.where((item) => item.state == _SyncItemState.pending).length;
  int get _acceptedCount =>
      _items.where((item) => item.state == _SyncItemState.accepted).length;
  int get _rejectedCount =>
      _items.where((item) => item.state == _SyncItemState.rejected).length;

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  void _showSnack(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _toggleOnline() {
    setState(() => _online = !_online);
    _showSnack(
      _online
          ? 'عاد الاتصال — يمكنك المزامنة الآن'
          : 'انقطع الاتصال — تُحفظ التغييرات محليًا',
    );
  }

  void _syncNow() {
    if (_syncing) return;
    if (!_online) {
      _showSnack('لا يوجد اتصال — ستبقى التغييرات معلّقة حتى العودة');
      return;
    }
    if (_pendingCount == 0) {
      _showSnack('لا تغييرات معلّقة — كل شيء متزامن');
      return;
    }
    setState(() => _syncing = true);
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 1450), () {
      if (!mounted) return;
      setState(() {
        for (final item in _items) {
          if (item.state == _SyncItemState.pending) {
            item.state = _SyncItemState.accepted;
          }
        }
        _syncing = false;
        _syncPulse++;
      });
      _showSnack('تمت المزامنة — كل التغييرات مقبولة');
    });
  }

  void _enterKiosk() => setState(() => _kioskActive = true);

  void _exitKiosk() {
    setState(() => _kioskActive = false);
    _showSnack('فُتح قفل الكشك — عدت إلى المزامنة');
  }

  String _avatarLetter() {
    final name = currentProfile(context)?.name.trim() ?? '';
    if (name.isEmpty) return 'م';
    return name.substring(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    if (_kioskActive) {
      return _KioskView(
        mode: _kioskMode,
        roster: _roster,
        onUnlocked: _exitKiosk,
      );
    }
    return RaqimCoverScaffold(
      coverHeight: 242,
      backdrop: RaqimBackdropVariant.deep,
      title: 'المزامنة والكشك',
      subtitle: 'العمل دون اتصال + القفل على شاشة واحدة',
      showBack: true,
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات الإدارية',
          onTap: () => context.push('/admin/notifications'),
        ),
        RaqimBarAvatar(
          label: _avatarLetter(),
          tooltip: 'حسابي',
          onTap: () => context.push('/admin/account'),
        ),
      ],
      cover: const _SyncCover(),
      slivers: _buildSlivers(),
    );
  }

  List<Widget> _buildSlivers() {
    final pending = _pendingCount;
    final statusLine = _online
        ? (pending > 0
              ? '$pending تغييرات معلّقة بانتظار المزامنة'
              : 'كل التغييرات مقبولة — لا شيء معلّق')
        : 'القراءة من الكاش · السجلات الجديدة تُحفظ محليًا';

    return <Widget>[
      const SliverToBoxAdapter(child: ConnectivityBanner()),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 0,
          child: _PaCard(
            color: _online ? _greenL : AppColors.amberTint,
            borderColor: Colors.transparent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _GlyphTile(
                      iconName: _online
                          ? RaqimIcons.cloudCheck
                          : RaqimIcons.cloudOff,
                      background: _online
                          ? AppColors.brand
                          : AppColors.amberTint,
                      foreground: _online
                          ? Colors.white
                          : AppColors.rewardText,
                      size: 44,
                      radius: 16,
                      iconSize: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _online
                                ? 'متصل بالخادم'
                                : 'غير متصل — وضع دون اتصال',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.body,
                              color: AppColors.textPrimary,
                            ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            statusLine,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.caption,
                              color: AppColors.textMuted,
                            ).copyWith(
                              fontWeight: FontWeight.w600,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _OnlineSwitch(
                      key: const Key('admin-sync-online'),
                      value: _online,
                      onChanged: (_) => _toggleOnline(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge(
                      label: 'مقبول $_acceptedCount',
                      color: AppColors.brand,
                      iconName: RaqimIcons.checkCircle,
                      tone: StatusBadgeTone.green,
                    ),
                    StatusBadge(
                      label: 'معلّق $pending',
                      color: AppColors.amber,
                      iconName: RaqimIcons.hourglass,
                      tone: StatusBadgeTone.amber,
                    ),
                    StatusBadge(
                      label: 'مرفوض $_rejectedCount',
                      color: AppColors.danger,
                      iconName: RaqimIcons.close,
                      tone: StatusBadgeTone.danger,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _SyncNowButton(
            key: const Key('admin-sync-now'),
            syncing: _syncing,
            pulse: _syncPulse,
            onPressed: _syncNow,
          ),
        ),
      ),
      if (_syncing)
        const SliverToBoxAdapter(
          child: Padding(padding: EdgeInsets.only(top: 9), child: _SyncProgressBar()),
        ),
      const SliverToBoxAdapter(
        child: RaqimReveal(
          index: 1,
          child: _Sect(
            title: 'طابور التغييرات',
            iconName: RaqimIcons.layers,
            note: '5 عناصر',
          ),
        ),
      ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => Padding(
            padding: EdgeInsets.only(
              bottom: index == _items.length - 1 ? 0 : 8,
            ),
            child: RaqimReveal(
              index: index + 2,
              child: _QueueRow(item: _items[index]),
            ),
          ),
          childCount: _items.length,
        ),
      ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 2,
          child: _Sect(
            title: 'وضع الكشك',
            iconName: RaqimIcons.kiosk,
            note: 'تجريبي · حضور / نقاط',
            noteAmber: true,
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: RaqimReveal(
          index: 3,
          child: _PaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _KioskModeTabs(
                  value: _kioskMode,
                  onChanged: (mode) => setState(() => _kioskMode = mode),
                ),
                const SizedBox(height: 10),
                Text(
                  'يقفل التطبيق على شاشة واحدة بلا تنقّل أو تبديل حساب أو خروج، حتى يُفتح برمز PIN الخاص بالمشرف.',
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w600, height: 1.6),
                ),
                const SizedBox(height: 11),
                AppButton(
                  key: const Key('admin-kiosk-go'),
                  label: 'تفعيل الكشك (تجريبي)',
                  iconName: RaqimIcons.kiosk,
                  variant: AppButtonVariant.success,
                  onPressed: _enterKiosk,
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }
}

/// Prototype-only palette values (s7-sync / s8-kiosk CSS literals).
const Color _greenL = Color(0xFFE1F5ED);
const Color _switchOff = Color(0xFFC9DAD5);
const Color _growTrack = Color(0xFFE3F0EB);
const Color _scanFlash = Color(0xFF7FE3BE);

/// Trial supervisor PIN (prototype `D.sync.pin`).
const String _kioskPin = '4821';
const String _mosqueName = 'جامع الفرقان';
const String _sessionLine = 'الجلسة 12 · دورة القرآن المكثفة';

// ── Cover ────────────────────────────────────────────────────────────────────

class _SyncCover extends StatelessWidget {
  const _SyncCover();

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
              iconName: RaqimIcons.syncIcon,
              label: 'LWW لكل حقل · طابور محلي',
            ),
            SizedBox(height: 8),
            RaqimCoverTitle(
              text: 'المزامنة والكشك',
              large: true,
              maxLines: 2,
            ),
            RaqimCoverSub(
              text:
                  'اعمل بلا إنترنت ثم زامن عند العودة — والكشك يقفل الجهاز على شاشة واحدة حتى PIN.',
              maxLines: 3,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shared sheet pieces ──────────────────────────────────────────────────────

/// `.pa-card`: paper surface, 1.5 hairline, squircle 33.6, padding 13/13/14.
class _PaCard extends StatelessWidget {
  const _PaCard({required this.child, this.color, this.borderColor});

  final Widget child;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 14),
      decoration: ShapeDecoration(
        color: color ?? AppColors.paper,
        shape: RaqimRadii.squircle(
          33.6,
          side: BorderSide(
            color: borderColor ?? AppColors.borderStructural,
            width: 1.5,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// `.r-tile`: squircle icon tile with explicit fill / glyph colours.
class _GlyphTile extends StatelessWidget {
  const _GlyphTile({
    required this.iconName,
    required this.background,
    required this.foreground,
    this.size = 44,
    this.radius = 16,
    this.iconSize = 22,
  });

  final String iconName;
  final Color background;
  final Color foreground;
  final double size;
  final double radius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: background,
        shape: RaqimRadii.squircle(radius),
      ),
      child: RaqimIcon(iconName, size: iconSize, color: foreground),
    );
  }
}

/// `.sect`: icon + title + optional `chip-note` (plain or amber).
class _Sect extends StatelessWidget {
  const _Sect({
    required this.title,
    required this.iconName,
    this.note,
    this.noteAmber = false,
  });

  final String title;
  final String iconName;
  final String? note;
  final bool noteAmber;

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    RaqimIcon(iconName, size: 18, color: AppColors.greenDeep),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.bodyLg,
                          color: AppColors.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              if (note != null) ...[
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.62,
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(9, 4, 9, 5),
                    decoration: ShapeDecoration(
                      color: noteAmber ? AppColors.amberTint : AppColors.soft,
                      shape: RaqimRadii.squircle(RaqimRadii.pill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (noteAmber) ...[
                          const RaqimIcon(
                            RaqimIcons.kiosk,
                            size: 13,
                            color: AppColors.rewardText,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            note,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.caption,
                              color: noteAmber
                                  ? AppColors.rewardText
                                  : AppColors.textSecondary,
                            ).copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

// ── Online switch (`.r-switch`) ──────────────────────────────────────────────

class _OnlineSwitch extends StatelessWidget {
  const _OnlineSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final duration = RaqimMotion.duration(
      context,
      const Duration(milliseconds: 180),
    );
    return Semantics(
      label: 'حالة الاتصال',
      button: true,
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: value ? AppColors.brand : _switchOff),
          duration: duration,
          builder: (context, color, child) {
            return Container(
              width: 54,
              height: 32,
              padding: const EdgeInsets.all(3),
              decoration: ShapeDecoration(
                color: color ?? _switchOff,
                shape: RaqimRadii.squircle(RaqimRadii.pill),
              ),
              child: child,
            );
          },
          child: AnimatedAlign(
            alignment: value
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            duration: RaqimMotion.duration(
              context,
              const Duration(milliseconds: 460),
            ),
            curve: RaqimMotion.spring,
            child: const SizedBox(
              width: 26,
              height: 26,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Sync now button + growth bar ─────────────────────────────────────────────

/// `.r-btn--lg`: 56 high, squircle 28, cta fill. The sync glyph spins while
/// syncing and the whole button pulses once when the run completes.
class _SyncNowButton extends StatefulWidget {
  const _SyncNowButton({
    super.key,
    required this.syncing,
    required this.pulse,
    required this.onPressed,
  });

  final bool syncing;
  final int pulse;
  final VoidCallback onPressed;

  @override
  State<_SyncNowButton> createState() => _SyncNowButtonState();
}

class _SyncNowButtonState extends State<_SyncNowButton>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final AnimationController _pulseCtl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _pulseScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: 1.04,
      ).chain(CurveTween(curve: RaqimMotion.out)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1.04,
        end: 1,
      ).chain(CurveTween(curve: RaqimMotion.soft)),
      weight: 60,
    ),
  ]).animate(_pulseCtl);

  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = RaqimMotion.reduced(context);
    _applySpin();
  }

  @override
  void didUpdateWidget(covariant _SyncNowButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncing != widget.syncing) _applySpin();
    if (oldWidget.pulse != widget.pulse && !_reduced) {
      _pulseCtl.forward(from: 0);
    }
  }

  void _applySpin() {
    if (widget.syncing && !_reduced) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
      _spin.value = 0;
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _pulseCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final syncing = widget.syncing;
    return Opacity(
      opacity: syncing ? 0.45 : 1,
      child: ScaleTransition(
        scale: _pulseScale,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: syncing ? null : widget.onPressed,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
            alignment: Alignment.center,
            decoration: ShapeDecoration(
              color: AppColors.cta,
              shape: RaqimRadii.squircle(28),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RotationTransition(
                  turns: _spin,
                  child: const RaqimIcon(
                    RaqimIcons.syncIcon,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      syncing ? 'جارٍ المزامنة…' : 'زامن الآن',
                      maxLines: 1,
                      style: RaqimType.styleOf(
                        RaqimType.title,
                        color: Colors.white,
                      ),
                    ),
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

/// `U.grow(64, 'teal')`: 9 high pill track, fill grows to 64%.
class _SyncProgressBar extends StatelessWidget {
  const _SyncProgressBar();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 9,
        child: ColoredBox(
          color: _growTrack,
          child: RaqimGrow(
            value: 0.64,
            child: Container(
              height: 9,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.tealLight,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Change queue (s7-sync) ───────────────────────────────────────────────────

enum _SyncItemState { accepted, pending, rejected }

class _SyncItem {
  _SyncItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.state,
    this.reason,
  });

  final String id;
  final String title;
  final String detail;
  final String? reason;
  _SyncItemState state;
}

List<_SyncItem> _initialSyncItems() => <_SyncItem>[
  _SyncItem(
    id: 's1',
    title: 'حضور · تمام جمال',
    detail: 'الجلسة 12 · 4:31 م',
    state: _SyncItemState.pending,
  ),
  _SyncItem(
    id: 's2',
    title: 'حفظ · صفحة 602 — أحمد محمد',
    detail: 'التقييم: جيد جدًا (2)',
    state: _SyncItemState.pending,
  ),
  _SyncItem(
    id: 's3',
    title: 'معاملة · يوسف حسن — 40 نقطة',
    detail: 'مكافأة حفظ صفحتين',
    state: _SyncItemState.pending,
  ),
  _SyncItem(
    id: 's4',
    title: 'حضور · هاشم عدنان',
    detail: 'الجلسة 11 · مكرر — E14',
    state: _SyncItemState.rejected,
    reason: 'حضور مكرر للطالب في الجلسة نفسها',
  ),
  _SyncItem(
    id: 's5',
    title: 'حفظ · صفحة 601 — عمر خالد',
    detail: 'التقييم: ممتاز (3)',
    state: _SyncItemState.accepted,
  ),
];

/// `.r-row` for one queued change.
class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.item});

  final _SyncItem item;

  @override
  Widget build(BuildContext context) {
    final (tileBg, tileFg, icon, tone, badgeLabel, badgeIcon) =
        switch (item.state) {
          _SyncItemState.accepted => (
            _greenL,
            AppColors.greenDeep,
            RaqimIcons.check,
            StatusBadgeTone.green,
            'مقبول',
            RaqimIcons.checkCircle,
          ),
          _SyncItemState.rejected => (
            AppColors.dangerTint,
            AppColors.danger,
            RaqimIcons.error,
            StatusBadgeTone.danger,
            'مرفوض',
            RaqimIcons.close,
          ),
          _SyncItemState.pending => (
            AppColors.amberTint,
            AppColors.rewardText,
            RaqimIcons.hourglass,
            StatusBadgeTone.amber,
            'معلّق',
            RaqimIcons.hourglass,
          ),
        };
    final reason = item.reason;
    final subtitle = reason == null ? item.detail : '${item.detail} · $reason';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(
          33.6,
          side: const BorderSide(
            color: AppColors.borderStructural,
            width: 1.5,
          ),
        ),
      ),
      child: Row(
        children: [
          _GlyphTile(
            iconName: icon,
            background: tileBg,
            foreground: tileFg,
            size: 40,
            radius: 15,
            iconSize: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodyLg,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w500, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          StatusBadge(
            label: badgeLabel,
            color: tileFg,
            iconName: badgeIcon,
            tone: tone,
          ),
        ],
      ),
    );
  }
}

// ── Kiosk mode tabs (`.tabs-slide`) ──────────────────────────────────────────

class _KioskModeTabs extends StatelessWidget {
  const _KioskModeTabs({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final points = value == 'points';
    final reduce = RaqimMotion.reduced(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: ShapeDecoration(
        color: AppColors.soft,
        shape: RaqimRadii.squircle(25.2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = ((constraints.maxWidth - 2) / 2).clamp(
            0.0,
            double.infinity,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  alignment: points
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 460),
                  curve: RaqimMotion.spring,
                  child: SizedBox(
                    width: buttonWidth,
                    height: 38,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: AppColors.cta,
                        shape: RaqimRadii.squircle(21),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _KioskTabButton(
                      key: const Key('admin-kiosk-mode-attendance'),
                      label: 'تسجيل الحضور',
                      iconName: RaqimIcons.checkCircle,
                      selected: !points,
                      onTap: () => onChanged('attendance'),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: _KioskTabButton(
                      key: const Key('admin-kiosk-mode-points'),
                      label: 'كشف النقاط',
                      iconName: RaqimIcons.star,
                      selected: points,
                      onTap: () => onChanged('points'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KioskTabButton extends StatelessWidget {
  const _KioskTabButton({
    super.key,
    required this.label,
    required this.iconName,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 38,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RaqimIcon(iconName, size: 15, color: fg),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    maxLines: 1,
                    style: RaqimType.styleOf(
                      RaqimType.buttonSm,
                      color: fg,
                    ).copyWith(fontWeight: FontWeight.w800),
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

// ── Kiosk mode (s8-kiosk) ────────────────────────────────────────────────────

enum _KioskAttendance { early, ontime, late, absent }

String _attendanceLabel(_KioskAttendance value) => switch (value) {
  _KioskAttendance.early => 'مبكر',
  _KioskAttendance.ontime => 'في الوقت',
  _KioskAttendance.late => 'متأخر',
  _KioskAttendance.absent => 'غائب',
};

int _attendancePoints(_KioskAttendance value) => switch (value) {
  _KioskAttendance.early => 5,
  _KioskAttendance.ontime => 3,
  _KioskAttendance.late => 1,
  _KioskAttendance.absent => 0,
};

class _KioskStudent {
  _KioskStudent({
    required this.id,
    required this.name,
    required this.letter,
    required this.points,
    required this.tone,
    this.attendance,
  });

  final String id;
  final String name;
  final String letter;
  final int points;
  final int tone;
  _KioskAttendance? attendance;

  String get team => 'حلقة الصفوة';
}

List<_KioskStudent> _demoRoster() => <_KioskStudent>[
  _KioskStudent(
    id: 'frq-532',
    name: 'أحمد محمد',
    letter: 'أ',
    points: 1240,
    tone: 0,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-541',
    name: 'يوسف حسن',
    letter: 'ي',
    points: 1310,
    tone: 1,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-548',
    name: 'عبد الرحمن علي',
    letter: 'ع',
    points: 1285,
    tone: 2,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-551',
    name: 'عمر خالد',
    letter: 'ع',
    points: 1180,
    tone: 3,
    attendance: _KioskAttendance.ontime,
  ),
  _KioskStudent(
    id: 'frq-556',
    name: 'مصطفى علي',
    letter: 'م',
    points: 1096,
    tone: 0,
    attendance: _KioskAttendance.late,
  ),
  _KioskStudent(
    id: 'frq-560',
    name: 'خالد سعيد',
    letter: 'خ',
    points: 980,
    tone: 1,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-563',
    name: 'سلمان ياسر',
    letter: 'س',
    points: 940,
    tone: 2,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-568',
    name: 'زيد إبراهيم',
    letter: 'ز',
    points: 890,
    tone: 3,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-571',
    name: 'حمزة أسامة',
    letter: 'ح',
    points: 860,
    tone: 0,
    attendance: _KioskAttendance.ontime,
  ),
  _KioskStudent(
    id: 'frq-574',
    name: 'بلال طارق',
    letter: 'ب',
    points: 820,
    tone: 1,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-578',
    name: 'أنس مروان',
    letter: 'أ',
    points: 770,
    tone: 2,
    attendance: _KioskAttendance.late,
  ),
  _KioskStudent(
    id: 'frq-580',
    name: 'معاذ سامر',
    letter: 'م',
    points: 690,
    tone: 3,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(
    id: 'frq-583',
    name: 'سعد فادي',
    letter: 'س',
    points: 610,
    tone: 0,
    attendance: _KioskAttendance.absent,
  ),
  _KioskStudent(
    id: 'frq-586',
    name: 'إبراهيم نبيل',
    letter: 'إ',
    points: 540,
    tone: 1,
    attendance: _KioskAttendance.early,
  ),
  _KioskStudent(id: 'frq-589', name: 'يحيى وليد', letter: 'ي', points: 460, tone: 2),
  _KioskStudent(
    id: 'frq-592',
    name: 'هاشم عدنان',
    letter: 'هـ',
    points: 380,
    tone: 3,
  ),
  _KioskStudent(id: 'frq-595', name: 'مالك رياض', letter: 'م', points: 290, tone: 0),
  _KioskStudent(id: 'frq-598', name: 'عمار تامر', letter: 'ع', points: 140, tone: 1),
];

class _KioskRecent {
  const _KioskRecent({
    required this.name,
    required this.letter,
    required this.tone,
    required this.detail,
    required this.badge,
    required this.badgeGreen,
  });

  final String name;
  final String letter;
  final int tone;
  final String detail;
  final String badge;
  final bool badgeGreen;
}

class _KioskSuccess {
  const _KioskSuccess({
    required this.letter,
    required this.tone,
    required this.title,
    required this.sub,
    required this.badge,
    required this.badgeGreen,
  });

  final String letter;
  final int tone;
  final String title;
  final String sub;
  final String badge;
  final bool badgeGreen;
}

String _kioskClock(DateTime now) {
  final h = now.hour;
  final hh = h > 12 ? h - 12 : (h == 0 ? 12 : h);
  final m = now.minute.toString().padLeft(2, '0');
  final suffix = h >= 12 ? 'م' : 'ص';
  return '$hh:$m $suffix';
}

const List<String> _arabicWeekdays = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> _arabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String _kioskDate(DateTime now) {
  final weekday = _arabicWeekdays[now.weekday - 1];
  final month = _arabicMonths[now.month - 1];
  return '$weekday ${now.day} $month ${now.year} · $_sessionLine';
}

class _KioskView extends StatefulWidget {
  const _KioskView({
    required this.mode,
    required this.roster,
    required this.onUnlocked,
  });

  final String mode;
  final List<_KioskStudent> roster;
  final VoidCallback onUnlocked;

  @override
  State<_KioskView> createState() => _KioskViewState();
}

class _KioskViewState extends State<_KioskView> {
  DateTime _now = DateTime.now();
  Timer? _clock;
  Timer? _successTimer;
  Timer? _successGoneTimer;
  Timer? _flashTimer;
  final List<_KioskRecent> _recent = <_KioskRecent>[];
  _KioskSuccess? _success;
  bool _successVisible = false;
  bool _flashing = false;

  bool get _pointsMode => widget.mode == 'points';
  String get _modeLabel => _pointsMode ? 'كشف النقاط' : 'تسجيل الحضور';

  int get _doneCount => widget.roster
      .where(
        (student) =>
            student.attendance != null &&
            student.attendance != _KioskAttendance.absent,
      )
      .length;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _successTimer?.cancel();
    _successGoneTimer?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  int _rankOf(_KioskStudent student) {
    final sorted = widget.roster.toList()
      ..sort((a, b) => b.points.compareTo(a.points));
    return sorted.indexWhere((entry) => entry.id == student.id) + 1;
  }

  void _simulateScan() {
    final roster = widget.roster;
    if (roster.isEmpty) return;
    _KioskStudent? student;
    for (final entry in roster) {
      if (entry.attendance == null) {
        student = entry;
        break;
      }
    }
    var already = false;
    if (student == null) {
      student = roster[_recent.length % roster.length];
      already = true;
    }
    final _KioskAttendance attendance;
    if (already) {
      attendance = student.attendance == _KioskAttendance.early
          ? _KioskAttendance.ontime
          : _KioskAttendance.early;
    } else {
      attendance = const <_KioskAttendance>[
        _KioskAttendance.early,
        _KioskAttendance.early,
        _KioskAttendance.ontime,
      ][_recent.length % 3];
    }
    student.attendance = attendance;
    final label = _attendanceLabel(attendance);
    final _KioskSuccess success;
    final _KioskRecent recent;
    if (_pointsMode) {
      final points = formatNumber(student.points);
      final available = formatNumber((student.points * 0.7).round());
      success = _KioskSuccess(
        letter: student.letter,
        tone: student.tone,
        title: student.name,
        sub:
            '${student.team} · المحصلة $points نقطة · #${_rankOf(student)}',
        badge: points,
        badgeGreen: false,
      );
      recent = _KioskRecent(
        name: student.name,
        letter: student.letter,
        tone: student.tone,
        detail: 'محصلة $points · المتاح $available',
        badge: points,
        badgeGreen: false,
      );
    } else {
      final pts = _attendancePoints(attendance);
      final early = attendance == _KioskAttendance.early;
      final time = early ? '3:58 م' : '4:06 م';
      success = _KioskSuccess(
        letter: student.letter,
        tone: student.tone,
        title:
            '${student.name} — $label${already ? ' (استبدال الوقت)' : ''}',
        sub: '${student.team} · ${student.id} · $time',
        badge: '+$pts',
        badgeGreen: early,
      );
      recent = _KioskRecent(
        name: student.name,
        letter: student.letter,
        tone: student.tone,
        detail: '$label · ${already ? 'إعادة مسح — استبدال' : 'مسح باركود'}',
        badge: '+$pts',
        badgeGreen: early,
      );
    }

    setState(() {
      _recent.insert(0, recent);
      _success = success;
      _successVisible = true;
      _flashing = true;
    });

    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _flashing = false);
    });
    _successTimer?.cancel();
    _successTimer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _successVisible = false);
    });
    _successGoneTimer?.cancel();
    _successGoneTimer = Timer(const Duration(milliseconds: 1950), () {
      if (mounted) setState(() => _success = null);
    });
  }

  Future<void> _openUnlock() async {
    final unlocked = await showAppSheet<bool>(
      context: context,
      maxWidth: 560,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => _KioskUnlockSheet(modeLabel: _modeLabel),
    );
    if (!mounted) return;
    if (unlocked == true) widget.onUnlocked();
  }

  @override
  Widget build(BuildContext context) {
    final recent = _recent.take(3).toList(growable: false);
    const white = Colors.white;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.teal,
        body: Stack(
          children: [
            const Positioned.fill(child: _KioskBackdrop()),
            Positioned.fill(
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // `.pa-status`
                      Row(
                        children: [
                          const RaqimIcon(
                            RaqimIcons.lock,
                            size: 13,
                            color: white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'وضع الكشك',
                            maxLines: 1,
                            style: RaqimType.styleOf(
                              RaqimType.label,
                              color: white,
                            ).copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _modeLabel,
                              maxLines: 1,
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                              style: RaqimType.styleOf(
                                RaqimType.label,
                                color: white,
                              ).copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const RaqimLogo(size: 36, brightness: Brightness.dark),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: RaqimCoverBadge(
                                iconName: RaqimIcons.kiosk,
                                label: '$_modeLabel · $_mosqueName',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      // `.kk-clock`
                      Column(
                        children: [
                          Text(
                            _kioskClock(_now),
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            style: RaqimType.styleOf(
                              RaqimType.display,
                              color: white,
                            ).copyWith(
                              fontWeight: FontWeight.w800,
                              fontFeatures: RaqimType.tabularFigures,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _kioskDate(_now),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: RaqimType.styleOf(
                              RaqimType.label,
                              color: white.withValues(alpha: 0.78),
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 316),
                          child: _KioskStage(
                            flashing: _flashing,
                            success: _success,
                            successVisible: _successVisible,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // `.kk-foot`
                      Row(
                        children: [
                          RaqimIcon(
                            _pointsMode ? RaqimIcons.star : RaqimIcons.users,
                            size: 17,
                            color: white,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _pointsMode
                                  ? 'آخر عمليات كشف النقاط'
                                  : 'آخر المسجّلين اليوم',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: RaqimType.styleOf(
                                RaqimType.bodySm,
                                color: white,
                              ).copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            height: 28,
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 1),
                            decoration: ShapeDecoration(
                              color: white.withValues(alpha: 0.16),
                              shape: RaqimRadii.squircle(
                                RaqimRadii.pill,
                                side: BorderSide(
                                  color: white.withValues(alpha: 0.25),
                                  width: 1.5,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const RaqimIcon(
                                  RaqimIcons.users,
                                  size: 13,
                                  color: white,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '$_doneCount / ${widget.roster.length}',
                                  maxLines: 1,
                                  textDirection: TextDirection.ltr,
                                  style: RaqimType.styleOf(
                                    RaqimType.caption,
                                    color: white,
                                  ).copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: RaqimType.tabularFigures,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'مسجّل',
                                  maxLines: 1,
                                  style: RaqimType.styleOf(
                                    RaqimType.caption,
                                    color: white,
                                  ).copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < recent.length; i++) ...[
                        if (i > 0) const SizedBox(height: 6),
                        _RecentTile(item: recent[i]),
                      ],
                      if (recent.isEmpty) const _RecentPlaceholder(),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _KioskButton(
                              key: const Key('admin-kiosk-sim'),
                              iconName: RaqimIcons.qr,
                              label: 'محاكاة مسح طالب',
                              filled: true,
                              onPressed: _simulateScan,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _KioskButton(
                            key: const Key('admin-kiosk-unlock'),
                            iconName: RaqimIcons.lock,
                            label: 'فتح القفل',
                            filled: false,
                            onPressed: _openUnlock,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          RaqimIcon(
                            RaqimIcons.info,
                            size: 12,
                            color: white.withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'لا تنقّل ولا تبديل حساب داخل الكشك · الفتح برمز PIN المشرف (تجربة: 4821)',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: RaqimType.styleOf(
                                RaqimType.micro,
                                color: white.withValues(alpha: 0.7),
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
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

/// Kiosk background: flat `--teal` with the two `.kk-shapes` circles.
class _KioskBackdrop extends StatelessWidget {
  const _KioskBackdrop();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: ColoredBox(
        color: AppColors.teal,
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: -80,
                  top: -70,
                  width: 220,
                  height: 220,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  left: -46,
                  bottom: 120,
                  width: 130,
                  height: 130,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.sun.withValues(alpha: 0.22),
                      shape: BoxShape.circle,
                    ),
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

/// `.kk-stage`: 250 high, max 316 wide, squircle 33.6, black 22% fill.
class _KioskStage extends StatelessWidget {
  const _KioskStage({
    required this.flashing,
    required this.success,
    required this.successVisible,
  });

  final bool flashing;
  final _KioskSuccess? success;
  final bool successVisible;

  @override
  Widget build(BuildContext context) {
    final accent = flashing ? _scanFlash : AppColors.sun;
    final reduce = RaqimMotion.reduced(context);
    final success = this.success;
    return Container(
      height: 250,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: const Color(0x38000000),
        shape: RaqimRadii.squircle(
          33.6,
          side: BorderSide(
            color: flashing
                ? _scanFlash.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.14),
            width: 1.5,
          ),
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _KioskGridPainter()),
              ),
            ),
          ),
          Center(child: _ScanFrame(accent: accent)),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: _ScanHint(),
          ),
          if (success != null)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: IgnorePointer(
                child: AnimatedSlide(
                  offset: successVisible
                      ? Offset.zero
                      : const Offset(0, -0.25),
                  duration: reduce
                      ? Duration.zero
                      : const Duration(milliseconds: 450),
                  curve: RaqimMotion.spring,
                  child: AnimatedOpacity(
                    opacity: successVisible ? 1 : 0,
                    duration: reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: _KioskSuccessCard(data: success),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `.sc-grid`: 28px white 7% grid painted behind the scan frame.
class _KioskGridPainter extends CustomPainter {
  const _KioskGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (double x = 28; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 28; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _KioskGridPainter oldDelegate) => false;
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                shape: RaqimRadii.squircle(
                  28,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.33),
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
          RaqimIcon(
            RaqimIcons.qr,
            size: 74,
            color: Colors.white.withValues(alpha: 0.85),
          ),
          _ScanLine(color: accent),
          Positioned(
            top: -4,
            right: -4,
            child: _CornerBracket(color: accent, topRight: true),
          ),
          Positioned(
            bottom: -4,
            left: -4,
            child: _CornerBracket(color: accent, topRight: false),
          ),
        ],
      ),
    );
  }
}

/// `.scan-line`: 4 high sun pill sweeping top 12 → 130 (alternate, 2.2s).
class _ScanLine extends StatefulWidget {
  const _ScanLine({required this.color});

  final Color color;

  @override
  State<_ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<_ScanLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (RaqimMotion.reduced(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Positioned(
          top: 12 + 118 * _controller.value,
          left: 12,
          right: 12,
          child: SizedBox(
            height: 4,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: widget.color,
                shape: RaqimRadii.squircle(RaqimRadii.pill),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// `.scan-frame::before/::after`: 32×32, 4px accent corner brackets.
class _CornerBracket extends StatelessWidget {
  const _CornerBracket({required this.color, required this.topRight});

  final Color color;
  final bool topRight;

  @override
  Widget build(BuildContext context) {
    final bar = BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    );
    return SizedBox(
      width: 32,
      height: 32,
      child: Stack(
        children: [
          if (topRight) ...[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 4,
              child: DecoratedBox(decoration: bar),
            ),
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: 4,
              child: DecoratedBox(decoration: bar),
            ),
          ] else ...[
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 4,
              child: DecoratedBox(decoration: bar),
            ),
            Positioned(
              top: 0,
              left: 0,
              bottom: 0,
              width: 4,
              child: DecoratedBox(decoration: bar),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScanHint extends StatelessWidget {
  const _ScanHint();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        'وجّه باركود الطالب نحو الماسح · frq-xxx',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: RaqimType.styleOf(
          RaqimType.label,
          color: Colors.white.withValues(alpha: 0.76),
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// `.kk-success`: paper card sliding in from the top of the stage.
class _KioskSuccessCard extends StatelessWidget {
  const _KioskSuccessCard({required this.data});

  final _KioskSuccess data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(22.4),
      ),
      child: Row(
        children: [
          _KioskAvatar(letter: data.letter, tone: data.tone, size: 32),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.label,
                    color: AppColors.textPrimary,
                  ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                ),
                Text(
                  data.sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: AppColors.textSecondary,
                  ).copyWith(fontWeight: FontWeight.w600, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _KioskBadge(label: data.badge, green: data.badgeGreen),
        ],
      ),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.item});

  final _KioskRecent item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: ShapeDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        shape: RaqimRadii.squircle(22.4),
      ),
      child: Row(
        children: [
          _KioskAvatar(letter: item.letter, tone: item.tone, size: 32),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: Colors.white,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  item.detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.caption,
                    color: Colors.white.withValues(alpha: 0.72),
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _KioskBadge(label: item.badge, green: item.badgeGreen),
        ],
      ),
    );
  }
}

class _RecentPlaceholder extends StatelessWidget {
  const _RecentPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.72,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        decoration: ShapeDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          shape: RaqimRadii.squircle(22.4),
        ),
        child: Row(
          children: [
            const RaqimIcon(RaqimIcons.hourglass, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'بانتظار أول مسح في هذه الجلسة…',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: RaqimType.styleOf(
                  RaqimType.label,
                  color: Colors.white,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KioskAvatar extends StatelessWidget {
  const _KioskAvatar({required this.letter, required this.tone, this.size = 32});

  final String letter;
  final int tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone % 4) {
      1 => (_greenL, AppColors.greenDeep),
      2 => (AppColors.tealTint, AppColors.teal),
      3 => (AppColors.amberTint, AppColors.rewardText),
      _ => (AppColors.soft, AppColors.textSecondary),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          letter,
          maxLines: 1,
          style: RaqimType.styleOf(
            RaqimType.bodySm,
            color: fg,
          ).copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _KioskBadge extends StatelessWidget {
  const _KioskBadge({required this.label, required this.green});

  final String label;
  final bool green;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 24),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: green ? AppColors.greenDeep : AppColors.tealTint,
        shape: RaqimRadii.squircle(RaqimRadii.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        textDirection: TextDirection.ltr,
        style: RaqimType.styleOf(
          RaqimType.caption,
          color: green ? Colors.white : AppColors.teal,
        ).copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// `.r-btn--sm` on the kiosk: `--green` fill or the translucent ghost.
class _KioskButton extends StatelessWidget {
  const _KioskButton({
    super.key,
    required this.iconName,
    required this.label,
    required this.filled,
    required this.onPressed,
  });

  final String iconName;
  final String label;
  final bool filled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final shape = RaqimRadii.squircle(
      22.4,
      side: filled
          ? BorderSide.none
          : BorderSide(color: Colors.white.withValues(alpha: 0.28), width: 2),
    );
    return Semantics(
      button: true,
      child: Material(
        color: filled
            ? AppColors.greenDeep
            : Colors.white.withValues(alpha: 0.12),
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RaqimIcon(iconName, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: RaqimType.styleOf(
                          RaqimType.buttonSm,
                          color: Colors.white,
                        ),
                      ),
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

/// Prototype `ctx.sheet` for «فتح قفل الكشك» — supervisor PIN only.
class _KioskUnlockSheet extends StatefulWidget {
  const _KioskUnlockSheet({required this.modeLabel});

  final String modeLabel;

  @override
  State<_KioskUnlockSheet> createState() => _KioskUnlockSheetState();
}

class _KioskUnlockSheetState extends State<_KioskUnlockSheet> {
  final TextEditingController _pin = TextEditingController();
  bool _error = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _submit() {
    if (_pin.text.trim() != _kioskPin) {
      setState(() => _error = true);
      _pin.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _pin.text.length,
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'فتح قفل الكشك',
              style: RaqimType.styleOf(
                RaqimType.title,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'للمشرف فقط — أدخل رمز PIN',
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: AppColors.textMuted,
              ).copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
              decoration: ShapeDecoration(
                color: _greenL,
                shape: RaqimRadii.squircle(33.6),
              ),
              child: Column(
                children: [
                  const _GlyphTile(
                    iconName: RaqimIcons.lock,
                    background: AppColors.brand,
                    foreground: Colors.white,
                    size: 52,
                    radius: 20,
                    iconSize: 25,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'الشاشة مقفلة على ${widget.modeLabel}',
                    textAlign: TextAlign.center,
                    style: RaqimType.styleOf(
                      RaqimType.body,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const RaqimIcon(
                        RaqimIcons.info,
                        size: 12,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'رمز التجربة: 4821',
                          maxLines: 1,
                          style: RaqimType.styleOf(
                            RaqimType.caption,
                            color: AppColors.textMuted,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text.rich(
              const TextSpan(
                children: [
                  TextSpan(text: 'رمز PIN '),
                  TextSpan(text: '*', style: TextStyle(color: AppColors.danger)),
                ],
              ),
              style: RaqimType.styleOf(
                RaqimType.label,
                color: AppColors.textPrimary,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('admin-kiosk-pin-field'),
              controller: _pin,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              textDirection: TextDirection.ltr,
              style: RaqimType.styleOf(
                RaqimType.body,
                color: AppColors.textPrimary,
              ),
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                hintText: '••••',
                counterText: '',
                prefixIcon: Padding(
                  padding: EdgeInsets.all(13),
                  child: RaqimIcon(
                    RaqimIcons.key,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                ),
                prefixIconConstraints: BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
              ),
            ),
            if (_error) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                decoration: ShapeDecoration(
                  color: AppColors.dangerTint,
                  shape: RaqimRadii.squircle(16.8),
                ),
                child: Row(
                  children: [
                    const RaqimIcon(
                      RaqimIcons.error,
                      size: 14,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'رمز PIN غير صحيح — حاول مجددًا',
                        style: RaqimType.styleOf(
                          RaqimType.label,
                          color: AppColors.danger,
                        ).copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            AppButton(
              key: const Key('admin-kiosk-pin-submit'),
              label: 'فتح القفل والعودة',
              iconName: RaqimIcons.unlock,
              variant: AppButtonVariant.success,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
