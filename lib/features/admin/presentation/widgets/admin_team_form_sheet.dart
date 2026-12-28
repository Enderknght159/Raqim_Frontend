import 'package:flutter/material.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/raqim_radii.dart';
import '../../../../core/theme/raqim_type.dart';
import '../../../../core/widgets/adaptive_sheet.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../shared/permissions.dart';
import '../../data/admin_refresh.dart';
import '../../data/admin_repository.dart';
import '../../domain/admin_models.dart';
import 'team_manager_sheet.dart';
import 'team_types_sheet.dart';

/// Result of a successful create/edit so the caller can refresh and, when
/// requested, open the saved team.
class AdminTeamFormResult {
  const AdminTeamFormResult({
    required this.teamId,
    required this.name,
    this.openAfterSave = false,
  });

  final int teamId;
  final String name;
  final bool openAfterSave;
}

/// Creates a team, or edits an existing one (name, type, teacher).
Future<AdminTeamFormResult?> showAdminTeamFormSheet(
  BuildContext context, {
  required AdminRepository repository,
  AdminTeamRow? team,
}) {
  return showAppSheet<AdminTeamFormResult>(
    context: context,
    maxWidth: 520,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) =>
        AdminTeamFormSheet(repository: repository, team: team),
  );
}

class AdminTeamFormSheet extends StatefulWidget {
  const AdminTeamFormSheet({super.key, required this.repository, this.team});

  final AdminRepository repository;
  final AdminTeamRow? team;

  @override
  State<AdminTeamFormSheet> createState() => _AdminTeamFormSheetState();
}

class _AdminTeamFormSheetState extends State<AdminTeamFormSheet> {
  final _name = TextEditingController();
  List<AdminContentItem> _types = const [];
  List<TeacherCandidate> _candidates = const [];
  int? _typeId;
  String _teacherName = '';
  int? _teacherUserId;
  bool _loading = true;
  bool _saving = false;
  bool _openAfterSave = false;
  String _error = '';

  bool get _isEdit => widget.team != null;

  @override
  void initState() {
    super.initState();
    _name.text = widget.team?.name ?? '';
    _teacherName = widget.team?.teacherName ?? '';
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
      final results = await Future.wait<Object?>([
        widget.repository.teamTypes(),
        widget.repository.teacherCandidates(),
      ]);
      final types = results[0]! as List<AdminContentItem>;
      final candidates = results[1]! as List<TeacherCandidate>;
      if (!mounted) return;
      setState(() {
        _types = types;
        _candidates = candidates;
        _loading = false;
      });
      _resolveInitialType();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendly(error);
      });
    }
  }

  void _resolveInitialType() {
    final team = widget.team;
    if (team == null) return;
    if (team.typeId != null && _types.any((type) => type.id == team.typeId)) {
      setState(() => _typeId = team.typeId);
      return;
    }
    final byName = _types
        .where((type) => type.name.trim() == team.typeName.trim())
        .firstOrNull;
    if (byName != null) setState(() => _typeId = byName.id);
  }

  Future<void> _pickTeacher() async {
    final result = await showTeamTeacherPicker(
      context,
      repository: widget.repository,
      candidates: _candidates,
      selected: _teacherName,
    );
    if (result == null || !mounted) return;
    if (result is TeacherCandidate) {
      setState(() {
        _teacherName = result.name;
        _teacherUserId = result.userId;
      });
    } else if (result is String && result.isEmpty) {
      setState(() {
        _teacherName = '';
        _teacherUserId = null;
      });
    }
  }

  Future<void> _manageTypes() async {
    await showTeamTypesSheet(context, repository: widget.repository);
    if (!mounted) return;
    await _load();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'أدخل اسم الحلقة أولًا.');
      return;
    }
    if (_typeId == null) {
      setState(() => _error = 'اختر نوع الحلقة.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final typeName = _types
        .where((type) => type.id == _typeId)
        .map((type) => type.name)
        .firstOrNull;
    try {
      final AdminTeamFormResult result;
      if (!_isEdit) {
        final id = await widget.repository.addTeam(
          name: name,
          teamTypeId: _typeId,
          typeName: typeName ?? '',
          teacherName: _teacherName,
        );
        result = AdminTeamFormResult(
          teamId: id,
          name: name,
          openAfterSave: _openAfterSave,
        );
      } else {
        final team = widget.team!;
        if (name != team.name || _typeId != team.typeId) {
          await widget.repository.updateTeam(
            team.id,
            name: name,
            teamTypeId: _typeId,
          );
        }
        if (_teacherName != team.teacherName) {
          if (_teacherName.isEmpty) {
            await widget.repository.removeTeamTeacher(team.id);
          } else if (_teacherUserId != null) {
            await widget.repository.setTeamTeacherById(
              team.id,
              _teacherUserId!,
            );
          } else {
            await widget.repository.setTeamTeacher(team.id, _teacherName);
          }
        }
        result = AdminTeamFormResult(teamId: team.id, name: name);
      }
      AdminRefresh.instance.teamsChanged();
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _friendly(error);
      });
    }
  }

  String _friendly(Object error) {
    if (error is ApiException) {
      final message = error.message();
      if (message.trim().isNotEmpty) return message;
    }
    return 'تعذّر حفظ الحلقة: $error';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppTokens>()!;
    final canEdit = canEditModule(context, 'teams');
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 0,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isEdit ? 'تعديل الحلقة' : 'حلقة جديدة',
              style: RaqimType.styleOf(
                RaqimType.h3,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('team-name-field'),
              controller: _name,
              autofocus: !_isEdit,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'اسم الحلقة'),
            ),
            const SizedBox(height: 12),
            if (_loading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: CircularProgressIndicator(color: tokens.brand),
                ),
              )
            else ...[
              DropdownButtonFormField<int>(
                key: const Key('team-type-field'),
                initialValue: _typeId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'نوع الحلقة (إلزامي)',
                ),
                hint: const Text('اختر النوع'),
                items: [
                  for (final type in _types)
                    DropdownMenuItem(
                      value: type.id,
                      child: Text(
                        type.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _typeId = value),
              ),
              if (_types.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'لا أنواع حلقات بعد — أضف نوعًا أولًا.',
                          style: RaqimType.styleOf(
                            RaqimType.bodySm,
                            color: tokens.dangerText,
                          ),
                        ),
                      ),
                      if (canEdit)
                        TextButton(
                          onPressed: _manageTypes,
                          child: const Text('إدارة الأنواع'),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              InkWell(
                onTap: canEdit ? _pickTeacher : null,
                borderRadius: BorderRadius.circular(RaqimRadii.md),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: ShapeDecoration(
                    shape: RaqimRadii.squircle(
                      RaqimRadii.md,
                      side: BorderSide(color: tokens.borderStructural),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.school_outlined,
                        size: 20,
                        color: tokens.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _teacherName.isEmpty
                              ? 'المعلم (اختياري)'
                              : _teacherName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _teacherName.isEmpty
                              ? RaqimType.styleOf(
                                  RaqimType.body,
                                  color: tokens.textMuted,
                                )
                              : RaqimType.styleOf(
                                  RaqimType.body,
                                  color: tokens.textPrimary,
                                ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Icon(Icons.expand_more, color: tokens.textSecondary),
                    ],
                  ),
                ),
              ),
              if (!_isEdit)
                CheckboxListTile(
                  key: const Key('team-open-after'),
                  value: _openAfterSave,
                  onChanged: (value) =>
                      setState(() => _openAfterSave = value == true),
                  title: const Text('فتح الحلقة بعد الإنشاء'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              if (_error.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _error,
                  style: RaqimType.styleOf(
                    RaqimType.bodySm,
                    color: tokens.dangerText,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AppButton(
                key: const Key('team-save'),
                label: _saving
                    ? 'جارٍ الحفظ…'
                    : (_isEdit ? 'حفظ التعديلات' : 'إنشاء الحلقة'),
                loading: _saving,
                icon: _isEdit ? Icons.save_outlined : Icons.add,
                onPressed: _saving || !canEdit ? null : _submit,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
