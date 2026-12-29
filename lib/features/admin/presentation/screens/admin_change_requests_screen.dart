import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/icons/raqim_icons.dart';
import '../../../../core/state/section_loader.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/raqim_contrast.dart';
import '../../../../core/theme/raqim_motion.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_shadows.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/connectivity_banner.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/raqim_backdrop.dart';
import '../../../../core/widgets/raqim_cover.dart';
import '../../../../core/widgets/raqim_cover_scaffold.dart';
import '../../../../core/widgets/raqim_feedback.dart';
import '../../../../core/widgets/raqim_icon.dart';
import '../../../../core/widgets/raqim_reveal.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/admin_models.dart';
import '../admin_navigation.dart';
import '../admin_shell.dart';

/// E14 — Change requests (prototype `s6-requests`): approve/reject student
/// edit requests under a 286 deep-green cover (no character), a back button
/// and the staff bar actions (notifications bell + account avatar).
///
/// The sheet keeps the prototype's four filter chips (`pending` by default)
/// and cards: student avatar + name + «field · date» + status, the old → new
/// diff pill row, and inline approve/reject for pending rows.
class AdminChangeRequestsScreen extends StatefulWidget {
  const AdminChangeRequestsScreen({super.key});

  @override
  State<AdminChangeRequestsScreen> createState() =>
      _AdminChangeRequestsScreenState();
}

class _AdminChangeRequestsScreenState extends State<AdminChangeRequestsScreen> {
  /// Bumped after every approve/reject (and pull-to-refresh) so the list
  /// refetches.
  int _revision = 0;

  /// Active chip of `[data-rfilters]`; `pending` is the prototype default.
  String _filter = 'pending';

  void _reload() {
    if (!mounted) return;
    setState(() => _revision++);
  }

  Future<void> _refresh() async => _reload();

  @override
  Widget build(BuildContext context) {
    final name = adminProfileOf(context)?.name.trim() ?? '';
    final letter = name.isEmpty ? 'م' : name.substring(0, 1);
    return RaqimCoverScaffold(
      coverHeight: 286,
      backdrop: RaqimBackdropVariant.deep,
      showBack: true,
      title: 'طلبات التغيير',
      actions: [
        RaqimBarButton(
          iconName: RaqimIcons.bell,
          dot: true,
          tooltip: 'الإشعارات الإدارية',
          onTap: () => context.push('/admin/notifications'),
        ),
        RaqimBarAvatar(
          label: letter,
          tooltip: 'حسابي',
          onTap: () => context.push('/admin/account'),
        ),
      ],
      cover: const _RequestsCover(),
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: ConnectivityBanner()),
        SliverToBoxAdapter(
          child: AsyncSection<List<AdminChangeRequest>>(
            cacheKey: 'admin-change-requests',
            cacheTtl: const Duration(seconds: 15),
            revision: _revision,
            skeleton: const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: AppLoadingView(compact: true)),
            ),
            errorBuilder: (context, retry) => Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SectionError(
                onRetry: retry,
                message: 'تعذر تحميل طلبات التغيير',
              ),
            ),
            load: () => AdminRepositoryScope.of(context).changeRequests(),
            builder: (context, requests) => _RequestsSheet(
              requests: requests,
              filter: _filter,
              onFilterChanged: (value) {
                if (value == _filter) return;
                setState(() => _filter = value);
              },
              onResolved: _reload,
            ),
          ),
        ),
      ],
    );
  }
}

/// Cover content for `s6-requests`: title (h1) and the single rule meta line.
class _RequestsCover extends StatelessWidget {
  const _RequestsCover();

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
            RaqimCoverTitle(
              text: 'طلبات تعديل البيانات',
              large: true,
              maxLines: 2,
            ),
            RaqimCoverSub(text: 'لا أحد يعتمد طلبه الذاتي', maxLines: 2),
          ],
        ),
      ),
    );
  }
}

/// Sheet body: filter chips + the card stack (or the contextual empty state).
class _RequestsSheet extends StatelessWidget {
  const _RequestsSheet({
    required this.requests,
    required this.filter,
    required this.onFilterChanged,
    required this.onResolved,
  });

  final List<AdminChangeRequest> requests;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final VoidCallback onResolved;

  static const List<({String value, String label})> _chips = [
    (value: 'pending', label: 'معلّق'),
    (value: 'all', label: 'الكل'),
    (value: 'approved', label: 'مقبول'),
    (value: 'rejected', label: 'مرفوض'),
  ];

  int _count(String value) => value == 'all'
      ? requests.length
      : requests.where((r) => r.status == value).length;

  @override
  Widget build(BuildContext context) {
    final rows = filter == 'all'
        ? requests
        : requests.where((r) => r.status == filter).toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final chip in _chips)
              _FilterChip(
                label: '${chip.label} (${_count(chip.value)})',
                selected: filter == chip.value,
                onTap: () => onFilterChanged(chip.value),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: EmptyState(
              title: 'لا توجد طلبات تعديل هنا',
              iconName: RaqimIcons.checkCircle,
              message: filter == 'pending'
                  ? 'كل الطلبات تمت معالجتها — ستظهر الطلبات الجديدة هنا.'
                  : 'جرّب فلترًا آخر لرؤية السجل.',
            ),
          )
        else
          RaqimFadePop(
            key: ValueKey(
              'cr-list-$filter-${requests.map((r) => '${r.id}:${r.status}').join(',')}',
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < rows.length; i++)
                  Padding(
                    padding: EdgeInsets.only(
                      bottom: i == rows.length - 1 ? 0 : 10,
                    ),
                    child: RaqimReveal(
                      index: i,
                      child: _RequestCard(
                        key: ValueKey<String>('change-request-${rows[i].id}'),
                        request: rows[i],
                        onResolved: onResolved,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Chip of `[data-rfilters]` (`.r-chip`): 38 high, soft fill; the active chip
/// is teal-tinted (`.r-chip.on.teal`).
class _FilterChip extends StatefulWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.selected ? AppColors.teal : AppColors.textSecondary;
    final duration = RaqimMotion.duration(context, RaqimMotion.pressColor);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1,
        duration: duration,
        curve: RaqimMotion.spring,
        child: Container(
          height: 38,
          padding: const EdgeInsets.fromLTRB(13, 0, 13, 1),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: widget.selected ? AppColors.tealTint : AppColors.soft,
            shape: RaqimRadii.squircle(RaqimRadii.r1),
          ),
          child: Text(
            widget.label,
            maxLines: 1,
            style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
          ),
        ),
      ),
    );
  }
}

typedef _StatusVisual = ({Color color, StatusBadgeTone tone, String icon});

_StatusVisual _statusVisual(String status) => switch (status) {
  'approved' => (
    color: AppColors.greenDeep,
    tone: StatusBadgeTone.green,
    icon: RaqimIcons.checkCircle,
  ),
  'rejected' => (
    color: AppColors.danger,
    tone: StatusBadgeTone.danger,
    icon: RaqimIcons.close,
  ),
  _ => (
    color: AppColors.amber,
    tone: StatusBadgeTone.amber,
    icon: RaqimIcons.hourglass,
  ),
};

/// One `req-card` (`.req-card`): student row + old → new diff + pending actions.
class _RequestCard extends StatelessWidget {
  const _RequestCard({super.key, required this.request, required this.onResolved});

  final AdminChangeRequest request;
  final VoidCallback onResolved;

  String _statusLabel(String status) => switch (status) {
    'approved' => 'مقبول',
    'rejected' => 'مرفوض',
    _ => 'معلّق',
  };

  @override
  Widget build(BuildContext context) {
    final status = _statusVisual(request.status);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: AppColors.paper,
        shape: RaqimRadii.squircle(
          RaqimRadii.r5,
          side: const BorderSide(
            color: AppColors.borderStructural,
            width: 1.5,
          ),
        ),
        shadows: RaqimShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _RequestAvatar(name: request.studentName),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.bodySm,
                        color: AppColors.textPrimary,
                      ).copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${request.fieldLabel} · ${formatDate(request.createdAt)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.caption,
                        color: AppColors.textMuted,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: _statusLabel(request.status),
                color: status.color,
                tone: status.tone,
                iconName: status.icon,
              ),
            ],
          ),
          const SizedBox(height: 9),
          _ValueChange(
            from: request.currentValue ?? '—',
            to: request.requestedValue,
          ),
          if (request.status == 'pending') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ReqButton(
                    label: 'اعتماد',
                    iconName: RaqimIcons.check,
                    primary: true,
                    onPressed: () async {
                      await AdminRepositoryScope.of(
                        context,
                      ).resolveChangeRequest(request.id, approve: true);
                      onResolved();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ReqButton(
                    label: 'رفض',
                    iconName: RaqimIcons.close,
                    onPressed: () async {
                      await AdminRepositoryScope.of(
                        context,
                      ).resolveChangeRequest(request.id, approve: false);
                      onResolved();
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// `avatar(r.letter, 'green', 'sm')` — 34 px deep-green circle with the
/// student's first letter.
class _RequestAvatar extends StatelessWidget {
  const _RequestAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter = trimmed.isEmpty ? '؟' : trimmed.substring(0, 1);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.greenDeep,
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          letter,
          maxLines: 1,
          style: RaqimType.styleOf(
            RaqimType.bodySm,
            color: RaqimSurface.greenDeep.on,
          ).copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

/// `r-btn r-btn--sm` (green approve / ghost reject): 42 high, squircle 22.4,
/// springs to 0.955 on press.
class _ReqButton extends StatefulWidget {
  const _ReqButton({
    required this.label,
    required this.iconName,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final String iconName;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  State<_ReqButton> createState() => _ReqButtonState();
}

class _ReqButtonState extends State<_ReqButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final fg = widget.primary ? RaqimSurface.greenDeep.on : AppColors.teal;
    final duration = RaqimMotion.duration(context, RaqimMotion.press);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onPressed,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.955 : 1,
        duration: duration,
        curve: RaqimMotion.spring,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: ShapeDecoration(
            color: widget.primary
                ? RaqimSurface.greenDeep.fill
                : AppColors.paper,
            shape: RaqimRadii.squircle(
              RaqimRadii.r2,
              side: widget.primary
                  ? BorderSide.none
                  : const BorderSide(color: AppColors.line3, width: 2),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RaqimIcon(widget.iconName, size: 16, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    style: RaqimType.styleOf(RaqimType.buttonSm, color: fg),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.req-diff`: page-coloured squircle tray holding old → new pills.
class _ValueChange extends StatelessWidget {
  const _ValueChange({required this.from, required this.to});

  final String from;
  final String to;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ShapeDecoration(
        color: AppColors.surfacePage,
        shape: RaqimRadii.squircle(RaqimRadii.r2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Wrap(
            spacing: 7,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ValuePill(
                value: from,
                background: AppColors.dangerTint,
                foreground: AppColors.danger,
                strikethrough: true,
                maxWidth: constraints.maxWidth,
              ),
              const RaqimIcon(
                RaqimIcons.arrowLeft,
                size: 16,
                color: AppColors.textMuted,
              ),
              _ValuePill(
                value: to,
                background: AppColors.greenTint,
                foreground: AppColors.greenDeep,
                maxWidth: constraints.maxWidth,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// `.diff-pill`: old value (danger tint, struck through) or new value (green
/// tint). Phone numbers / digits isolate LTR like `.diff-pill.ltr`.
class _ValuePill extends StatelessWidget {
  const _ValuePill({
    required this.value,
    required this.background,
    required this.foreground,
    required this.maxWidth,
    this.strikethrough = false,
  });

  final String value;
  final Color background;
  final Color foreground;
  final double maxWidth;
  final bool strikethrough;

  static final RegExp _ltrStart = RegExp(r'^[+\d]');

  @override
  Widget build(BuildContext context) {
    final ltr = _ltrStart.hasMatch(value);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
        decoration: ShapeDecoration(
          color: background,
          shape: RaqimRadii.squircle(RaqimRadii.r1),
        ),
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: ltr ? TextAlign.right : null,
          style: RaqimType.styleOf(
            RaqimType.caption,
            color: foreground,
          ).copyWith(
            fontWeight: FontWeight.w700,
            height: 1.5,
            decoration: strikethrough ? TextDecoration.lineThrough : null,
            decorationColor: foreground,
          ),
        ),
      ),
    );
  }
}
