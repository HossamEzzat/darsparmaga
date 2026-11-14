import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/catalog.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../academic/presentation/workflow_cubit.dart';
import '../../academic/presentation/workflow_page.dart';
import '../../records/presentation/record_editor.dart';
import '../../records/presentation/records_page.dart';

class FinalExamPage extends StatefulWidget {
  const FinalExamPage({super.key});
  @override
  State<FinalExamPage> createState() => _FinalExamPageState();
}

class _FinalExamPageState extends State<FinalExamPage> {
  SchoolRecord? exam;
  String? error;
  bool busy = true;
  final repo = GetIt.I<SchoolRepository>();
  late final WorkflowCubit workflow = WorkflowCubit(repo);

  @override
  void dispose() {
    workflow.close();
    super.dispose();
  }

  Future<bool> canChange() async =>
      !workflow.dirty ||
      await confirm(
        context,
        'لديك درجات لم تُحفظ. هل تريد ترك التعديلات والمتابعة؟',
        confirmLabel: 'ترك التعديلات',
      );

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final settings = await repo.get('settings', 'general');
      final rows = await repo.list(
        'exams',
        year: settings?.text('currentYearId'),
        limit: 200,
      );
      if (mounted) {
        setState(() {
          exam = rows.records.where((r) => !r.archived).firstOrNull;
          busy = false;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          busy = false;
        });
      }
    }
  }

  Future<void> edit() async {
    if (!await canChange() || !mounted) return;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => RecordEditor(module: moduleFor('exams'), record: exam),
    );
    if (data == null) return;
    setState(() => busy = true);
    try {
      await repo.save(
        'exams',
        exam?.id ?? 'final_exam_${DateTime.now().microsecondsSinceEpoch}',
        data,
      );
      await load();
    } catch (e) {
      if (mounted) {
        setState(() {
          error = friendlyError(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: PageHeader(
          title: 'امتحان نهاية الدفعة',
          subtitle: exam == null
              ? 'أضف الموعد والدرجة النهائية مرة واحدةحدة.'
              : '${exam!.title} • من ${exam!.number('maxScore')}',
          trailing: busy
              ? null
              : Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: edit,
                      icon: Icon(
                        exam == null ? Icons.add : Icons.edit_outlined,
                      ),
                      label: Text(exam == null ? 'إعداد الامتحان' : 'تعديل'),
                    ),
                    if (exam != null)
                      IconButton(
                        tooltip: 'إزالة أو استعادة',
                        onPressed: () async {
                          if (!await canChange() || !context.mounted) return;
                          await manageRecords(
                            context,
                            'exams',
                            allowCreate: false,
                          );
                          if (mounted) {
                            setState(() => busy = true);
                            await load();
                          }
                        },
                        icon: const Icon(Icons.more_horiz),
                      ),
                  ],
                ),
        ),
      ),
      if (busy) const LinearProgressIndicator(minHeight: 2),
      if (error != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ErrorBlock(message: error!, onRetry: load),
        ),
      if (!busy && exam == null)
        const Expanded(
          child: EmptyState(
            icon: Icons.assignment_outlined,
            title: 'لا امتحان بعد',
            message: 'عندما يتحدد الموعد، أضفه هنا وسجّل درجات الطلاب مباشرة.',
          ),
        ),
      if (!busy && exam != null)
        Expanded(
          child: WorkflowPage(
            key: ValueKey('${exam!.id}-${exam!.data['updatedAt']}'),
            controller: workflow,
            initialMode: 'exam',
            initialId: exam!.id,
            lockMode: true,
          ),
        ),
    ],
  );
}
