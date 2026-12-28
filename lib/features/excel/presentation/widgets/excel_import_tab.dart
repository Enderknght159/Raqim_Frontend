import 'package:flutter/material.dart';

import '../../data/excel_file_io.dart';
import '../../data/excel_repository.dart';
import '../../domain/excel_models.dart';
import 'excel_import_history.dart';
import 'excel_import_wizard.dart';

/// Import tab: wizard + history (with undo) in one scroll view.
class ExcelImportTab extends StatefulWidget {
  const ExcelImportTab({
    super.key,
    required this.repository,
    required this.saver,
    required this.picker,
    required this.entities,
    this.sliver = false,
  });

  final ExcelRepository repository;
  final ExcelFileSaver saver;
  final ExcelFilePicker picker;
  final List<ExcelEntity> entities;

  /// When true, renders a sliver for [RaqimCoverScaffold]'s CustomScrollView
  /// instead of an independent [ListView].
  final bool sliver;

  @override
  State<ExcelImportTab> createState() => _ExcelImportTabState();
}

class _ExcelImportTabState extends State<ExcelImportTab> {
  int _historyRevision = 0;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      ExcelImportWizard(
        repository: widget.repository,
        saver: widget.saver,
        picker: widget.picker,
        entities: widget.entities,
        onHistoryChanged: () {
          if (!mounted) return;
          setState(() => _historyRevision++);
        },
      ),
      const SizedBox(height: 20),
      ExcelImportHistory(
        repository: widget.repository,
        revision: _historyRevision,
      ),
    ];
    if (widget.sliver) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }
    return ListView(padding: const EdgeInsets.all(16), children: children);
  }
}
