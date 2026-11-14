import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/reference_field.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../records/presentation/record_editor.dart';
import 'workflow_cubit.dart';

class WorkflowPage extends StatelessWidget {
  const WorkflowPage({
    super.key,
    this.initialMode = 'attendance',
    this.initialId,
    this.lockMode = false,
  });
  final String initialMode;
  final String? initialId;
  final bool lockMode;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => WorkflowCubit(GetIt.I<SchoolRepository>()),
    child: _WorkflowBody(
      initialMode: initialMode,
      initialId: initialId,
      lockMode: lockMode,
    ),
  );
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

  Future<void> prepare() async {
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
      if (widget.initialId != null) {
        await select(widget.initialId);
        return;
      }
      final rows = await repo.list(source, year: year, group: group, limit: 200);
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

  Future<void> createSource() async {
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
    if (ok && mounted) await select(target);
  }

  Future<void> select(String? value) async {
    if (value == null) return;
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
      ? 'تسجيل حضور وغياب'
      : mode == 'homework'
      ? 'تسجيل عمل الواجبات'
      : 'تسجيل درجات الامتحانات';

  String get subtitle => mode == 'attendance'
      ? 'اختر حصة اليوم أو أضف حصة، ثم حدّد الغائب أو المتأخر واحفظ.'
      : mode == 'homework'
      ? 'أضف واجبًا ثم سجّل من أنجزه. الطلاب ظاهرون تلقائيًا.'
      : 'أضف امتحانًا ثم سجّل درجة كل طالب واحفظ.';

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WorkflowCubit, WorkflowState>(
        builder: (context, state) {
          final cubit = context.read<WorkflowCubit>();
          final labels = mode == 'homework'
              ? submissionLabels
              : attendanceLabels;
          final ready =
              id != null && !state.busy && cubit.target?.id == id;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    PageHeader(title: title, subtitle: subtitle),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (widget.initialId == null && !widget.lockMode)
                              SizedBox(
                                width: 260,
                                child: DropdownButtonFormField<String>(
                                  initialValue: mode,
                                  decoration: const InputDecoration(
                                    labelText: 'نوع التسجيل',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'attendance',
                                      child: Text('حضور الحصص'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'exam',
                                      child: Text('درجات الاختبار'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'homework',
                                      child: Text('تسليم الواجب'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    context.read<WorkflowCubit>().reset();
                                    setState(() {
                                      mode = v!;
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
                            if (year != null &&
                                group != null &&
                                widget.initialId == null)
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
                            if (widget.initialId == null)
                              OutlinedButton.icon(
                                onPressed: year == null ? null : createSource,
                                icon: const Icon(Icons.add),
                                label: Text(
                                  mode == 'attendance'
                                      ? 'إضافة حصة'
                                      : mode == 'homework'
                                      ? 'إضافة واجب'
                                      : 'إضافة امتحان',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (preparationError != null) ...[
                      const SizedBox(height: 12),
                      ErrorBlock(
                        message: preparationError!,
                        onRetry: prepare,
                      ),
                    ],
                    if (id == null &&
                        !state.busy &&
                        preparationError == null) ...[
                      const SizedBox(height: 12),
                      const EmptyState(
                        icon: Icons.playlist_add_check_outlined,
                        title: 'ابدأ السجل',
                        message:
                            'أضف السجل أولًا، ثم ستظهر قائمة طلابك تلقائيًا.',
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (state.busy) const LoadingBlock(label: 'تحميل الطلاب…'),
                    if (state.error != null)
                      ErrorBlock(message: state.error!),
                    if (ready) ...[
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'الطلاب (${state.students.length})',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          OutlinedButton(
                            onPressed: cubit.markAll,
                            child: Text(
                              mode == 'homework'
                                  ? 'الكل: تم التسليم'
                                  : 'الكل: حاضر',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (state.students.isEmpty)
                        const EmptyState(
                          icon: Icons.people_outline,
                          title: 'لا يوجد طلاب',
                          message:
                              'أضف طالبًا من صفحة الطلاب وسيظهر هنا تلقائيًا.',
                        )
                      else
                        for (final s in state.students)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: surfaceRaised,
                                          foregroundColor: accentSoft,
                                          child: Text(
                                            s.title.isEmpty
                                                ? '?'
                                                : s.title.characters.first,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            s.title,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    StatusChoiceChips(
                                      value:
                                          state.records[s.id]?['status']
                                              as String?,
                                      options: labels,
                                      onChanged: (v) =>
                                          cubit.update(s.id, 'status', v),
                                    ),
                                    if (mode != 'attendance') ...[
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: 160,
                                        child: TextFormField(
                                          key: ValueKey('$id-${s.id}-score'),
                                          initialValue: state
                                              .records[s.id]?['score']
                                              ?.toString(),
                                          keyboardType: TextInputType.number,
                                          decoration: InputDecoration(
                                            labelText:
                                                'الدرجة من ${cubit.target?.number('maxScore')}',
                                          ),
                                          onChanged: (v) => cubit.update(
                                            s.id,
                                            'score',
                                            num.tryParse(v),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      key: ValueKey('$id-${s.id}-note'),
                                      initialValue:
                                          state.records[s.id]?['notes']
                                              as String?,
                                      decoration: const InputDecoration(
                                        labelText: 'ملاحظات (اختياري)',
                                      ),
                                      onChanged: (v) =>
                                          cubit.update(s.id, 'notes', v),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ],
                ),
              ),
              if (ready)
                Material(
                  color: surface,
                  elevation: 8,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'احفظ بعد تحديد الحالات',
                              style: Theme.of(context).textTheme.bodyMedium,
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
                    ),
                  ),
                ),
            ],
          );
        },
      );
}
