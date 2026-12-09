import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/empty_state.dart';
import '../../../../shared/permissions.dart';
import '../widgets/people_directory.dart';

/// «المدرسون» — full-screen home for the teacher list (was a People segment).
class AdminTeachersScreen extends StatefulWidget {
  const AdminTeachersScreen({super.key});

  @override
  State<AdminTeachersScreen> createState() => _AdminTeachersScreenState();
}

class _AdminTeachersScreenState extends State<AdminTeachersScreen> {
  int _revision = 0;

  @override
  Widget build(BuildContext context) {
    final allowed = canViewModule(context, 'teams');
    return Scaffold(
      appBar: AppBar(title: const Text('المدرسون')),
      body: allowed
          ? AdminPeopleTeachersPane(
              revision: _revision,
              openRoute: _openTeacher,
            )
          : const EmptyState(
              title: 'لا صلاحية',
              icon: Icons.lock_outline,
              message: 'لا صلاحية لعرض المدرسين',
            ),
    );
  }

  Future<void> _openTeacher(String path) async {
    await context.push(path);
    if (mounted) setState(() => _revision++);
  }
}
