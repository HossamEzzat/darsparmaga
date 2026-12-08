import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/reference_field.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../cohort/presentation/session_log.dart';
import '../../records/presentation/record_editor.dart';
import '../../records/presentation/records_page.dart';
import 'workflow_cubit.dart';

class WorkflowPage extends StatelessWidget {
  const WorkflowPage({
    super.key,
    this.initialMode = 'attendance',
    this.initialId,
    this.lockMode = false,
    this.controller,
  });
  final String initialMode;
  final String? initialId;
  final bool lockMode;
  final WorkflowCubit? controller;
  @override
  Widget build(BuildContext context) {
    final child = _WorkflowBody(
      initialMode: initialMode,
      initialId: initialId,
      lockMode: lockMode,
    );
    if (controller != null) {
      return BlocProvider.value(value: controller!, child: child);
    }
    return BlocProvider(
      create: (_) => WorkflowCubit(GetIt.I<SchoolRepository>()),
      child: child,
    );
  }
}

class _WorkflowBody extends StatefulWidget {
  const _WorkflowBody({
    required this.initialMode,
    this.initialId,
    this.lockMode = false,
  });
  final String initialMode;
  final String? initialId;
  final bool lockMode;
  @override
  State<_WorkflowBody> createState() => _WorkflowBodyState();
}

class _WorkflowBodyState extends State<_WorkflowBody> {
  String mode = 'attendance', source = 'sessions';
  String? year, group, id;
  String? preparationError;
  int selectorVersion = 0;
  final notesOpen = <String>{};

  @override
  void initState() {
    super.initState();
    mode = widget.initialMode;
    source = mode == 'exam'
        ? 'exams'
        : mode == 'homework'
        ? 'homework'
        : 'sessions';
    WidgetsBinding.instance.addPostFrameCallback((_) => prepare());
  }

  Future<void> prepare({bool useInitial = true}) async {
    try {
      final repo = GetIt.I<SchoolRepository>();
      await repo.command('prepareCohort', {});
      final settings = (await repo.get('settings', 'general'))!;
      if (!mounted) return;
      setState(() {
        year = settings.text('currentYearId');
        group = settings.text('currentGroupId');
        preparationError = null;
      });
      if (useInitial && widget.initialId != null) {
        await select(widget.initialId);
        return;
      }
      final rows = await repo.list(
        source,
        year: year,
        group: group,
        limit: 200,
      );
      final active = rows.records.where((r) => !r.archived).toList()
        ..sort(
          (a, b) => b
              .text(source == 'homework' ? 'dueDate' : 'date')
              .compareTo(a.text(source == 'homework' ? 'dueDate' : 'date')),
        );
      if (mounted && active.isNotEmpty) await select(active.first.id);
    } catch (e) {
      if (mounted) setState(() => preparationError = friendlyError(e));
    }
  }

  Future<bool> canChange() async {
    if (!context.read<WorkflowCubit>().dirty) return true;
    return confirm(
      context,
      'لديك تعديلات لم تُحفظ. هل تريد تركها والمتابعة؟',
      confirmLabel: 'ترك التعديلات',
    );
  }

  Future<void> manage() async {
    if (!await canChange() || !mounted) return;
    await manageRecords(context, source);
    if (!mounted) return;
    context.read<WorkflowCubit>().reset();
    setState(() => id = null);
    await prepare(useInitial: false);
  }

  Future<void> editSource() async {
    if (!await canChange() || !mounted) return;
    final current = context.read<WorkflowCubit>().target;
    if (current == null) return;
    final value = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => RecordEditor(module: moduleFor(source), record: current),
    );
    if (value == null || !mounted) return;
    final ok = await perform(
      context,
      () => GetIt.I<SchoolRepository>().save(source, current.id, value),
    );
    if (ok && mounted) {
      context.read<WorkflowCubit>().dirty = false;
      await select(current.id);
    }
  }

  Future<void> quickSession() async {
    if (!await canChange() || !mounted) return;
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const QuickSessionDialog(),
    );
    if (created == null || !mounted) return;
    final target = 'session_${DateTime.now().microsecondsSinceEpoch}';
    final ok = await perform(
      context,
      () => GetIt.I<SchoolRepository>().save('sessions', target, {
        'title': created['title'],
        'date': created['date'],
        'startTime': '09:00',
        'endTime': '10:00',
      }),
    );
    if (ok && mounted) {
      context.read<WorkflowCubit>().dirty = false;
      await select(target);
    }
  }

  Future<void> createSource() async {
    if (!await canChange() || !mounted) return;
    final value = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => RecordEditor(module: moduleFor(source)),
    );
    if (value == null || !mounted) return;
    final target = 'record_${DateTime.now().microsecondsSinceEpoch}';
    final ok = await perform(
      context,
      () => GetIt.I<SchoolRepository>().save(source, target, value),
    );
    if (ok && mounted) {
      context.read<WorkflowCubit>().dirty = false;
      await select(target);
    }
  }

  Future<void> select(String? value) async {
    if (value == null) return;
    if (!await canChange()) {
      if (mounted) setState(() => selectorVersion++);
      return;
    }
    if (!mounted) return;
    setState(() => id = value);
    try {
      final record = await GetIt.I<SchoolRepository>().get(source, value);
      if (record != null && mounted) {
        await context.read<WorkflowCubit>().load(record, mode);
      }
    } catch (e) {
      if (mounted) setState(() => preparationError = friendlyError(e));
    }
  }

  String get title => mode == 'attendance'
      ? 'حضور اليوم'
      : mode == 'homework'
      ? 'الواجبات'
      : 'امتحانات وكويزات';

  String get subtitle => mode == 'attendance'
      ? 'اضغط حاضر أو غائب لكل طالب، ثم احفظ. درجة الحضور تُحسب تلقائيًا في تقرير الطالب.'
      : mode == 'homework'
      ? 'سجّل التسليم، ثم درجة الواجب ودرجة شكل الواجب إن وجدت.'
      : 'أضف امتحانًا أو كويزًا، ثم سجّل درجات الطلاب واحفظ.';

  String get sourceLabel => mode == 'attendance'
      ? 'الحصة'
      : mode == 'homework'
      ? 'الواجب'
      : 'امتحان/كويز';

  String get addLabel => mode == 'attendance'
      ? 'إضافة حصة'
      : mode == 'homework'
      ? 'إضافة واجب'
      : 'إضافة امتحان/كويز';

  String get editLabel => mode == 'attendance'
      ? 'تعديل الحصة'
      : mode == 'homework'
      ? 'تعديل الواجب'
      : 'تعديل الامتحان/الكويز';

  String get manageLabel => mode == 'attendance'
      ? 'إدارة الحصص'
      : mode == 'homework'
      ? 'إدارة الواجبات'
      : 'إدارة الامتحانات والكويزات';

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<WorkflowCubit, WorkflowState>(
    builder: (context, state) {
      final cubit = context.read<WorkflowCubit>();
      final labels = mode == 'homework' ? submissionLabels : attendanceLabels;
      final ready = id != null && !state.busy && cubit.target?.id == id;
      final simpleAttendance = mode == 'attendance' && widget.lockMode;
      return Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                PageHeader(
                  title: title,
                  subtitle: subtitle,
                  trailing: PopupMenuButton<String>(
                    key: const Key('workflow-more'),
                    tooltip: 'خيارات السجل',
                    onSelected: (action) {
                      if (action == 'add') {
                        if (mode == 'attendance') {
                          quickSession();
                        } else {
                          createSource();
                        }
                      }
                      if (action == 'edit' && ready) editSource();
                      if (action == 'manage') {
                        if (mode == 'attendance') {
                          context.go('/sessions');
                        } else {
                          manage();
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'add', child: Text(addLabel)),
                      if (ready)
                        PopupMenuItem(value: 'edit', child: Text(editLabel)),
                      PopupMenuItem(value: 'manage', child: Text(manageLabel)),
                    ],
                  ),
                ),
                if (!widget.lockMode)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'attendance',
                          label: Text('حضور'),
                          icon: Icon(Icons.how_to_reg, size: 18),
                        ),
                        ButtonSegment(
                          value: 'homework',
                          label: Text('واجب'),
                          icon: Icon(Icons.task_alt, size: 18),
                        ),
                        ButtonSegment(
                          value: 'exam',
                          label: Text('امتحان'),
                          icon: Icon(Icons.grade_outlined, size: 18),
                        ),
                      ],
                      selected: {mode},
                      onSelectionChanged: (v) {
                        context.read<WorkflowCubit>().reset();
                        setState(() {
                          mode = v.first;
                          source = mode == 'attendance'
                              ? 'sessions'
                              : mode == 'exam'
                              ? 'exams'
                              : 'homework';
                          id = null;
                        });
                        prepare();
                      },
                    ),
                  ),
                if (year != null && group != null && simpleAttendance)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            cubit.target?.text('title').isNotEmpty == true
                                ? cubit.target!.text('title')
                                : 'اختر حصة',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            cubit.target == null
                                ? 'أنشئ حصة أو ارجع للسجل'
                                : arabicDayLabel(cubit.target!.text('date')),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: state.busy ? null : quickSession,
                                icon: const Icon(Icons.add),
                                label: const Text('حصة جديدة'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => context.go('/sessions'),
                                icon: const Icon(Icons.event_note_outlined),
                                label: const Text('سجل الحصص'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                else if (year != null && group != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: ReferenceField(
                              key: ValueKey(
                                '$mode-$group-$selectorVersion-${cubit.target?.data['updatedAt']}',
                              ),
                              collection: source,
                              label: sourceLabel,
                              year: year,
                              group: group,
                              value: id,
                              onChanged: select,
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: state.busy ? null : createSource,
                            icon: const Icon(Icons.add),
                            label: const Text('جديد'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (preparationError != null) ...[
                  const SizedBox(height: 12),
                  ErrorBlock(message: preparationError!, onRetry: prepare),
                ],
                if (id == null && !state.busy && preparationError == null) ...[
                  const SizedBox(height: 16),
                  EmptyState(
                    icon: Icons.playlist_add_check_outlined,
                    title: 'ابدأ ب$sourceLabel',
                    message: simpleAttendance
                        ? 'أنشئ حصة اليوم ثم سجّل من حضر.'
                        : 'أضف $sourceLabel جديدًا أو اختر من القائمة أعلاه.',
                    action: FilledButton.icon(
                      onPressed: simpleAttendance ? quickSession : createSource,
                      icon: const Icon(Icons.add),
                      label: Text(addLabel),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (state.busy) const LoadingBlock(label: 'تحميل الطلاب…'),
                if (state.error != null) ErrorBlock(message: state.error!),
                if (ready) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'الطلاب (${state.students.length})',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      if (mode != 'exam')
                        TextButton(
                          onPressed: cubit.markAll,
                          child: Text(
                            mode == 'homework' ? 'الكل سلّم' : 'الكل حاضر',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (state.students.isEmpty)
                    const EmptyState(
                      icon: Icons.people_outline,
                      title: 'لا يوجد طلاب',
                      message: 'أضف طالبًا من الرئيسية أو قائمة الطلاب.',
                    )
                  else
                    for (final s in state.students)
                      _StudentRow(
                        name: s.title,
                        status: state.records[s.id]?['status'] as String?,
                        labels: labels,
                        simpleAttendance: simpleAttendance,
                        showScore: mode != 'attendance',
                        showFormScore: mode == 'homework',
                        maxScore: cubit.target?.number('maxScore'),
                        score: state.records[s.id]?['score']?.toString(),
                        formScore: state.records[s.id]?['formScore']
                            ?.toString(),
                        notes: state.records[s.id]?['notes'] as String?,
                        notesOpen: notesOpen.contains(s.id),
                        onToggleNotes: () => setState(() {
                          if (!notesOpen.add(s.id)) notesOpen.remove(s.id);
                        }),
                        onStatus: (v) => cubit.update(s.id, 'status', v),
                        onScore: (v) =>
                            cubit.update(s.id, 'score', num.tryParse(v)),
                        onFormScore: (v) =>
                            cubit.update(s.id, 'formScore', num.tryParse(v)),
                        onNotes: (v) => cubit.update(s.id, 'notes', v),
                        scoreKey: ValueKey('$id-${s.id}-score'),
                        formScoreKey: ValueKey('$id-${s.id}-form'),
                        notesKey: ValueKey('$id-${s.id}-note'),
                      ),
                ],
              ],
            ),
          ),
          if (ready)
            Material(
              color: surface,
              elevation: 10,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          cubit.dirty
                              ? 'يوجد تغييرات غير محفوظة'
                              : 'جاهز للحفظ',
                          style: TextStyle(
                            color: cubit.dirty ? warning : Colors.white60,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => perform(context, cubit.save),
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('حفظ'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.name,
    required this.status,
    required this.labels,
    this.simpleAttendance = false,
    required this.showScore,
    this.showFormScore = false,
    required this.maxScore,
    required this.score,
    this.formScore,
    required this.notes,
    required this.notesOpen,
    required this.onToggleNotes,
    required this.onStatus,
    required this.onScore,
    this.onFormScore,
    required this.onNotes,
    required this.scoreKey,
    this.formScoreKey,
    required this.notesKey,
  });
  final String name;
  final String? status;
  final Map<String, String> labels;
  final bool simpleAttendance;
  final bool showScore;
  final bool showFormScore;
  final num? maxScore;
  final String? score;
  final String? formScore;
  final String? notes;
  final bool notesOpen;
  final VoidCallback onToggleNotes;
  final ValueChanged<String> onStatus;
  final ValueChanged<String> onScore;
  final ValueChanged<String>? onFormScore;
  final ValueChanged<String> onNotes;
  final Key scoreKey;
  final Key? formScoreKey;
  final Key notesKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: surfaceRaised,
                  foregroundColor: accentSoft,
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'ملاحظة',
                  onPressed: onToggleNotes,
                  icon: Icon(
                    notesOpen || (notes?.isNotEmpty ?? false)
                        ? Icons.sticky_note_2
                        : Icons.sticky_note_2_outlined,
                    size: 20,
                    color: (notes?.isNotEmpty ?? false)
                        ? warning
                        : Colors.white54,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (simpleAttendance)
              _AttendanceChoices(status: status, onStatus: onStatus)
            else
              StatusChoiceChips(
                value: status,
                options: labels,
                onChanged: onStatus,
              ),
            if (showScore) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: scoreKey,
                      initialValue: score,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: showFormScore
                            ? 'درجة الواجب / $maxScore'
                            : 'الدرجة من $maxScore',
                        isDense: true,
                      ),
                      onChanged: onScore,
                    ),
                  ),
                  if (showFormScore && onFormScore != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        key: formScoreKey,
                        initialValue: formScore,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'شكل الواجب / $maxScore',
                          isDense: true,
                        ),
                        onChanged: onFormScore,
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (notesOpen) ...[
              const SizedBox(height: 10),
              TextFormField(
                key: notesKey,
                initialValue: notes,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة',
                  isDense: true,
                ),
                onChanged: onNotes,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _AttendanceChoices extends StatelessWidget {
  const _AttendanceChoices({required this.status, required this.onStatus});
  final String? status;
  final ValueChanged<String> onStatus;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: _StatusButton(
              label: 'حاضر',
              selected: status == 'present',
              color: success,
              onTap: () => onStatus('present'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatusButton(
              label: 'غائب',
              selected: status == 'absent',
              color: danger,
              onTap: () => onStatus('absent'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _StatusButton(
              label: 'متأخر',
              selected: status == 'late',
              color: warning,
              compact: true,
              onTap: () => onStatus('late'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _StatusButton(
              label: 'بعذر',
              selected: status == 'excused',
              color: accentSoft,
              compact: true,
              onTap: () => onStatus('excused'),
            ),
          ),
        ],
      ),
    ],
  );
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.compact = false,
  });
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? color.withValues(alpha: 0.22) : surfaceRaised,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: compact ? 40 : 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : Colors.white70,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    ),
  );
}
