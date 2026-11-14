import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/reference_field.dart';
import 'workflow_cubit.dart';

class WorkflowPage extends StatelessWidget {
  const WorkflowPage({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => WorkflowCubit(GetIt.I<SchoolRepository>()),
    child: const _WorkflowBody(),
  );
}

class _WorkflowBody extends StatefulWidget {
  const _WorkflowBody();
  @override
  State<_WorkflowBody> createState() => _WorkflowBodyState();
}

class _WorkflowBodyState extends State<_WorkflowBody> {
  String mode = 'attendance', source = 'sessions';
  String? year, group, id;
  Future<void> select(String? value) async {
    if (value == null) return;
    setState(() => id = value);
    await perform(context, () async {
      final record = await GetIt.I<SchoolRepository>().get(source, value);
      if (record != null && mounted) {
        await context.read<WorkflowCubit>().load(record, mode);
      }
    });
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<WorkflowCubit, WorkflowState>(
    builder: (context, state) {
      final cubit = context.read<WorkflowCubit>();
      final labels = mode == 'homework' ? submissionLabels : attendanceLabels;
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'الحضور والتقييم',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text('اختر العام والمجموعة ثم الحصة أو الاختبار أو الواجب.'),
          const SizedBox(height: 24),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              SizedBox(
                width: 280,
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: mode,
                  items: const [
                    DropdownMenuItem(
                      value: 'attendance',
                      child: Text('حضور الحصص'),
                    ),
                    DropdownMenuItem(
                      value: 'exam',
                      child: Text('حضور ودرجات الاختبار'),
                    ),
                    DropdownMenuItem(
                      value: 'homework',
                      child: Text('تسليم وتقييم الواجب'),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    mode = v!;
                    source = mode == 'attendance'
                        ? 'sessions'
                        : mode == 'exam'
                        ? 'exams'
                        : 'homework';
                    id = null;
                  }),
                ),
              ),
              SizedBox(
                width: 240,
                child: ReferenceField(
                  collection: 'academicYears',
                  label: 'العام الدراسي',
                  value: year,
                  onChanged: (v) => setState(() {
                    year = v;
                    group = null;
                    id = null;
                  }),
                ),
              ),
              SizedBox(
                width: 240,
                child: ReferenceField(
                  collection: 'groups',
                  label: 'المجموعة',
                  year: year,
                  value: group,
                  onChanged: (v) => setState(() {
                    group = v;
                    id = null;
                  }),
                ),
              ),
              if (year != null && group != null)
                SizedBox(
                  width: 280,
                  child: ReferenceField(
                    key: ValueKey('$mode-$group'),
                    collection: source,
                    label: mode == 'attendance'
                        ? 'الحصة'
                        : mode == 'exam'
                        ? 'الاختبار'
                        : 'الواجب',
                    year: year,
                    group: group,
                    value: id,
                    onChanged: select,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (state.busy) const LinearProgressIndicator(),
          if (state.error != null) Text(state.error!),
          if (id != null && !state.busy && cubit.target?.id == id) ...[
            Wrap(
              spacing: 16,
              runSpacing: 12,
              children: [
                OutlinedButton(
                  onPressed: cubit.markAll,
                  child: Text(
                    mode == 'homework'
                        ? 'تحديد الكل: تم التسليم'
                        : 'تحديد الكل: حاضر',
                  ),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    if (await confirm(
                          context,
                          'حفظ السجل؟ ستُحدّث القيم المسجلة سابقًا مع الاحتفاظ بسجل التعديل.',
                        ) &&
                        context.mounted) {
                      await perform(context, cubit.save);
                    }
                  },
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('حفظ السجل'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (state.students.isEmpty)
              const Text(
                'لا يوجد طلاب مسجلون في هذه المجموعة. أضف عضويات أولًا.',
              ),
            for (final s in state.students)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(width: 190, child: Text(s.title)),
                        SizedBox(
                          width: 150,
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(
                              '${s.id}-${state.records[s.id]?['status']}',
                            ),
                            initialValue:
                                state.records[s.id]?['status'] as String?,
                            decoration: const InputDecoration(
                              labelText: 'الحالة',
                            ),
                            items: labels.entries
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e.key,
                                    child: Text(e.value),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => cubit.update(s.id, 'status', v),
                          ),
                        ),
                        if (mode != 'attendance')
                          SizedBox(
                            width: 130,
                            child: TextFormField(
                              key: ValueKey('$id-${s.id}-score'),
                              initialValue: state.records[s.id]?['score']
                                  ?.toString(),
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText:
                                    'من ${cubit.target?.number('maxScore')}',
                              ),
                              onChanged: (v) =>
                                  cubit.update(s.id, 'score', num.tryParse(v)),
                            ),
                          ),
                        SizedBox(
                          width: 220,
                          child: TextFormField(
                            key: ValueKey('$id-${s.id}-note'),
                            initialValue:
                                state.records[s.id]?['notes'] as String?,
                            decoration: const InputDecoration(
                              labelText: 'ملاحظات',
                            ),
                            onChanged: (v) => cubit.update(s.id, 'notes', v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      );
    },
  );
}
