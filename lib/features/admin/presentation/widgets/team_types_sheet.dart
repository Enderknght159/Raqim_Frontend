import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_refresh.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';

/// Team-type manager: list with usage counts, add/edit custom types, and
/// delete only unused ones. System types are read-only.
Future<void> showTeamTypesSheet(
  BuildContext context, {
  required AdminRepository repository,
}) {
  return showAppSheet<void>(
    context: context,
    maxWidth: 560,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => TeamTypesSheet(repository: repository),
  );
}

class TeamTypesSheet extends StatefulWidget {
  const TeamTypesSheet({super.key, required this.repository});

  final AdminRepository repository;

  @override
  State<TeamTypesSheet> createState() => _TeamTypesSheetState();
}

class _TeamTypesSheetState extends State<TeamTypesSheet> {
  final _name = TextEditingController();
  List<AdminContentItem> _types = const [];
  List<AdminTeamRow> _teams = const [];
  bool _usageKnown = false;
  bool _loading = true;
  bool _saving = false;
  String _error = '';
  int? _editingId;
  bool _creating = false;
  bool _quranTasmi = false;
  bool _matn = false;
  bool _attendance = false;
  bool _points = false;

  bool get _canEdit => canEditModule(context, 'teams');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final typesFuture = widget.repository.teamTypes();
      final teamsFuture = _teamsOrNull();
      final types = await typesFuture;
      final teams = await teamsFuture;
      if (!mounted) return;
      setState(() {
        _types = types;
        _teams = teams ?? const [];
        _usageKnown = teams != null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendly(error);
      });
    }
  }

  Future<List<AdminTeamRow>?> _teamsOrNull() async {
    try {
      return await widget.repository.teams();
    } catch (_) {
      return null;
    }
  }

  /// Usage as reported by the API (`teamsCount`, including its real zero).
  /// The old server omits `teamsCount`; the model then leaves it at `0`, so a
  /// zero falls back to the client-derived count. `null` means the team list
  /// could not be read and the server gave no non-zero count.
  int? _usage(AdminContentItem type) {
    if (type.teamTypeTeamsCount > 0) return type.teamTypeTeamsCount;
    if (!_usageKnown) return null;
    return _derivedUsage(type);
  }

  int _derivedUsage(AdminContentItem type) {
    var count = 0;
    for (final team in _teams) {
      if (team.typeId != null && type.id != 0) {
        if (team.typeId == type.id) count++;
      } else if (team.typeName.trim() == type.name.trim()) {
        count++;
      }
    }
    return count;
  }

  void _startCreate() {
    setState(() {
      _creating = true;
      _editingId = null;
      _error = '';
      _name.text = '';
      _quranTasmi = false;
      _matn = false;
      _attendance = false;
      _points = false;
    });
  }

  void _startEdit(AdminContentItem type) {
    setState(() {
      _creating = false;
      _editingId = type.id;
      _error = '';
      _name.text = type.name;
      final permissions = type.teamTypePermissions;
      _quranTasmi = permissions.quranTasmi;
      _matn = permissions.matn;
      _attendance = permissions.attendance;
      _points = permissions.points;
    });
  }

  void _cancelEdit() {
    setState(() {
      _creating = false;
      _editingId = null;
      _error = '';
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'أدخل اسم نوع الحلقة أولًا.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final permissions = TeamTypePermissions(
      quranTasmi: _quranTasmi,
      matn: _matn,
      attendance: _attendance,
      points: _points,
    );
    try {
      if (_creating) {
        await widget.repository.addTeamType(name, permissions: permissions);
      } else if (_editingId != null) {
        await widget.repository.updateTeamType(
          _editingId!,
          name: name,
          permissions: permissions,
        );
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _creating = false;
        _editingId = null;
      });
      AdminRefresh.instance.teamsChanged();
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _friendly(error);
      });
    }
  }

  Future<void> _delete(AdminContentItem type) async {
    if (_saving) return;
    if (type.teamTypeIsSystem) {
      _notice('نوع نظامي لا يمكن حذفه.');
      return;
    }
    final used = _usage(type);
    if (used != null && used > 0) {
      _notice(
        'النوع «${type.name}» مستخدم في $used حلقة — انقل الحلقات أولًا.',
      );
      return;
    }
    final confirmed = await showRaqimDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف نوع الحلقة'),
        content: Text('حذف النوع «${type.name}»؟ لا يمكن التراجع.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await widget.repository.deleteTeamType(type.id);
      if (!mounted) return;
      AdminRefresh.instance.teamsChanged();
      setState(() => _saving = false);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (error is ApiException && error.statusCode == 409) {
        await _handleDeleteConflict(type, error);
        return;
      }
      _notice(_friendly(error));
    }
  }

  /// The backend rejects a delete with `409` and a body
  /// `{error: "type_in_use"|"system_type", teamsCount}`. The API client only
  /// keeps `code`/`message`, so refresh the list and report the authoritative
  /// state instead of guessing.
  Future<void> _handleDeleteConflict(
    AdminContentItem type,
    ApiException error,
  ) async {
    await _load();
    if (!mounted) return;
    final current = _types.where((item) => item.id == type.id).firstOrNull;
    final name = current?.name ?? type.name;
    if (current?.teamTypeIsSystem ?? type.teamTypeIsSystem) {
      _notice('النوع «$name» نظامي ولا يمكن حذفه.');
      return;
    }
    final used = current == null ? null : _usage(current);
    if (used != null && used > 0) {
      _notice('النوع «$name» مستخدم في $used حلقة — لا يمكن حذفه.');
      return;
    }
    final serverMessage = error.message().trim();
    _notice(
      serverMessage.isNotEmpty
          ? serverMessage
          : 'رفض الخادم حذف النوع (409): النوع محمي أو مستخدم.',
    );
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _friendly(Object error) {
    if (error is ApiException) {
      final message = error.message();
      if (message.trim().isNotEmpty) return message;
      if (error.statusCode == 409) {
        return 'النوع مستخدم في حلقات ولا يمكن حذفه.';
      }
    }
    return 'تعذّرت العملية: $error';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 0,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'أنواع الحلقات',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: RaqimType.styleOf(
                        RaqimType.h3,
                        color: tokens.textPrimary,
                      ),
                    ),
                  ),
                  if (_canEdit)
                    TextButton.icon(
                      onPressed: _saving ? null : _startCreate,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('نوع جديد'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: CircularProgressIndicator(color: tokens.brand),
                  ),
                )
              else if (_error.isNotEmpty && _types.isEmpty)
                AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _error,
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: tokens.dangerText,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _load,
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                )
              else ...[
                if (_creating || _editingId != null) ...[
                  _editor(tokens),
                  const SizedBox(height: 12),
                ],
                if (_types.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'لا أنواع بعد. أضف نوع حلقة واحدًا على الأقل.',
                      textAlign: TextAlign.center,
                      style: RaqimType.styleOf(
                        RaqimType.body,
                        color: tokens.textMuted,
                      ),
                    ),
                  )
                else
                  for (final type in _types) ...[
                    _typeRow(tokens, type),
                    const SizedBox(height: 8),
                  ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _editor(AppTokens tokens) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _creating ? 'نوع حلقة جديد' : 'تعديل نوع الحلقة',
            style: RaqimType.styleOf(
              RaqimType.title,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('type-name-field'),
            controller: _name,
            autofocus: _creating,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(labelText: 'الاسم'),
          ),
          const SizedBox(height: 10),
          Text(
            'الصلاحيات',
            style: RaqimType.styleOf(
              RaqimType.label,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _permissionChip('حفظ وتسميع', _quranTasmi, (value) {
                setState(() => _quranTasmi = value);
              }),
              _permissionChip('متون', _matn, (value) {
                setState(() => _matn = value);
              }),
              _permissionChip('حضور', _attendance, (value) {
                setState(() => _attendance = value);
              }),
              _permissionChip('نقاط', _points, (value) {
                setState(() => _points = value);
              }),
            ],
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _error,
              style: RaqimType.styleOf(
                RaqimType.bodySm,
                color: tokens.dangerText,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  key: const Key('type-save'),
                  label: _saving ? 'جارٍ الحفظ…' : 'حفظ',
                  loading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _saving ? null : _cancelEdit,
                child: const Text('إلغاء'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _permissionChip(
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return FilterChip(
      label: Text(label),
      selected: value,
      onSelected: _saving ? null : onChanged,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _typeRow(AppTokens tokens, AdminContentItem type) {
    final used = _usage(type);
    final details = <String>[
      if (used == null)
        'الاستخدام غير معروف'
      else if (used == 0)
        'غير مستخدم'
      else
        'مستخدم في $used حلقة',
    ];
    return Container(
      key: Key('type-row-${type.id}'),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsetsDirectional.only(
        start: 12,
        end: 4,
        top: 6,
        bottom: 6,
      ),
      decoration: ShapeDecoration(
        color: tokens.surfaceCard,
        shape: RaqimRadii.squircle(
          RaqimRadii.r2,
          side: BorderSide(
            color: _editingId == type.id
                ? tokens.brandBorder
                : tokens.borderStructural,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _typeIcon(type),
            key: Key('type-icon-${type.id}'),
            size: 18,
            color: type.teamTypeIsSystem ? tokens.info : tokens.brandText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        type.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RaqimType.styleOf(
                          RaqimType.body,
                          color: tokens.textPrimary,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (type.teamTypeIsSystem) ...[
                      const SizedBox(width: 6),
                      Text(
                        'نظامي',
                        style: RaqimType.styleOf(
                          RaqimType.caption,
                          color: tokens.info,
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  details.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (_canEdit && !type.teamTypeIsSystem) ...[
            IconButton(
              key: Key('type-edit-${type.id}'),
              tooltip: (used ?? 0) > 0
                  ? 'النوع مستخدم — لا يُعدّل'
                  : 'تعديل النوع',
              onPressed: _saving || (used ?? 0) > 0
                  ? null
                  : () => _startEdit(type),
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
            IconButton(
              key: Key('type-delete-${type.id}'),
              tooltip: (used ?? 0) > 0
                  ? 'النوع مستخدم — لا يُحذف'
                  : 'حذف النوع',
              onPressed: _saving ? null : () => _delete(type),
              icon: Icon(
                Icons.delete_outline,
                size: 18,
                color: (used ?? 0) > 0
                    ? tokens.textMuted
                    : tokens.dangerText,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Icon per stable server `kind`, falling back to the type's write switches
  /// (then the generic hub) for custom kinds the client does not know yet.
  IconData _typeIcon(AdminContentItem type) {
    final permissions = type.teamTypePermissions;
    return switch ((type.teamTypeKind ?? '').trim().toLowerCase()) {
      'quran' ||
      'qurantasmi' ||
      'memorization' ||
      'hifz' ||
      'halaqa' => Icons.menu_book_outlined,
      'matn' || 'general' => Icons.auto_stories_outlined,
      'tajweed' || 'recitation' => Icons.record_voice_over_outlined,
      'points' || 'rewards' => Icons.stars_outlined,
      'attendance' => Icons.how_to_reg_outlined,
      'custom' => Icons.category_outlined,
      _ when permissions.quranTasmi => Icons.menu_book_outlined,
      _ when permissions.matn => Icons.auto_stories_outlined,
      _ when permissions.attendance => Icons.how_to_reg_outlined,
      _ when permissions.points => Icons.stars_outlined,
      _ => Icons.hub_outlined,
    };
  }
}
