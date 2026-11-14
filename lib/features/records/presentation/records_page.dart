import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/catalog.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/ui_kit.dart';
import 'record_editor.dart';
import 'records_cubit.dart';

class RecordsPage extends StatelessWidget {
  const RecordsPage({
    super.key,
    required this.collection,
    this.allowCreate = true,
  });
  final String collection;
  final bool allowCreate;
  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey(collection),
    create: (_) =>
        RecordsCubit(GetIt.I<SchoolRepository>(), collection)..load(),
    child: _RecordsBody(
      module: moduleFor(collection),
      allowCreate: allowCreate,
    ),
  );
}

class _RecordsBody extends StatefulWidget {
  const _RecordsBody({required this.module, required this.allowCreate});
  final ModuleSpec module;
  final bool allowCreate;
  @override
  State<_RecordsBody> createState() => _RecordsBodyState();
}

class _RecordsBodyState extends State<_RecordsBody> {
  String status = 'active';
  bool saving = false;
  String query = '';
  bool descending = false;
  bool get students => widget.module.collection == 'students';

  Future<void> edit([SchoolRecord? record]) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => RecordEditor(module: widget.module, record: record),
    );
    if (data != null && mounted) {
      setState(() => saving = true);
      final ok = await context.read<RecordsCubit>().save(record?.id, data);
      if (!mounted) return;
      setState(() => saving = false);
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(record == null ? 'تمت الإضافة' : 'تم حفظ التعديلات'),
          ),
        );
      }
    }
  }

  Future<void> toggleRecord(RecordsCubit cubit, SchoolRecord record) async {
    final removing = !record.archived;
    final ok = await confirm(
      context,
      removing
          ? 'إزالة «${record.title}» من القائمة؟\nسيُحتفظ بسجله ويمكن استعادته من قائمة المُزالين.'
          : 'استعادة «${record.title}» إلى القائمة؟',
      confirmLabel: removing ? 'إزالة' : 'استعادة',
      destructive: removing,
    );
    if (!ok || !mounted) return;
    if (!removing &&
        widget.module.collection == 'exams' &&
        cubit.state.records.any((r) => !r.archived && r.id != record.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يوجد امتحان حالي. أزله أولًا قبل استعادة امتحان آخر.'),
        ),
      );
      return;
    }
    setState(() => saving = true);
    final saved = await cubit.save(record.id, {
      ...record.data,
      'status': removing ? 'archived' : 'active',
    });
    if (!mounted) return;
    setState(() => saving = false);
    if (saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            removing
                ? 'تمت الإزالة • يمكنك الاستعادة من المُزالين'
                : 'تمت الاستعادة',
          ),
        ),
      );
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<RecordsCubit, RecordsState>(
    listener: (c, s) {
      if (s.error != null) {
        ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(s.error!)));
      }
    },
    builder: (context, state) {
      final cubit = context.read<RecordsCubit>();
      final records =
          state.records
              .where(
                (r) =>
                    (status == 'all' || (status == 'archived') == r.archived) &&
                    (r.title.contains(query) || r.text('code').contains(query)),
              )
              .toList()
            ..sort(
              (a, b) => descending
                  ? b.title.compareTo(a.title)
                  : a.title.compareTo(b.title),
            );
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          PageHeader(
            title: widget.module.label,
            subtitle: students
                ? 'أضف بالاسم فقط، وعدّل أو أزل من بطاقة الطالب'
                : 'إضافة وتعديل وإزالة • يمكنك استعادة المُزالين',
            trailing: widget.allowCreate
                ? FilledButton.icon(
                    onPressed: saving ? null : () => edit(),
                    icon: const Icon(Icons.add),
                    label: Text('إضافة ${widget.module.singular}'),
                  )
                : null,
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  onChanged: (v) => setState(() => query = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'بحث في الصفحة الحالية',
                  ),
                ),
              ),
              DropdownButton<String>(
                value: status,
                items: [
                  const DropdownMenuItem(
                    value: 'all',
                    child: Text('كل الحالات'),
                  ),
                  DropdownMenuItem(
                    value: 'active',
                    child: Text(students ? 'في المجموعة' : 'الحالية'),
                  ),
                  DropdownMenuItem(value: 'archived', child: Text('المُزالون')),
                ],
                onChanged: (v) => setState(() => status = v!),
              ),
              IconButton(
                tooltip: 'عكس ترتيب الأسماء',
                onPressed: () => setState(() => descending = !descending),
                icon: const Icon(Icons.sort_by_alpha),
              ),
              IconButton(
                tooltip: 'تحديث',
                onPressed: state.loading ? null : () => cubit.load(),
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (state.loading) const LoadingBlock(),
          if (records.isEmpty && !state.loading)
            EmptyState(
              icon: students
                  ? Icons.people_outline
                  : Icons.folder_open_outlined,
              title: students ? 'لا طلاب في هذه القائمة' : 'لا توجد سجلات',
              message: students
                  ? 'أضف طالبًا بالاسم فقط، أو غيّر التصفية لعرض المُزالين.'
                  : 'ابدأ بإضافة سجل أو غيّر البحث والتصفية.',
              action: widget.allowCreate
                  ? FilledButton.icon(
                      onPressed: saving ? null : () => edit(),
                      icon: const Icon(Icons.add),
                      label: Text('إضافة ${widget.module.singular}'),
                    )
                  : null,
            ),
          for (final r in records)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        r.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (r.text('date').isNotEmpty ||
                          r.text('dueDate').isNotEmpty ||
                          r.archived)
                        Text(
                          r.archived
                              ? 'مُزال • السجل محفوظ'
                              : (r.text('date').isNotEmpty
                                    ? r.text('date')
                                    : r.text('dueDate')),
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (students)
                            TextButton.icon(
                              onPressed: () => context.go('/students/${r.id}'),
                              icon: const Icon(Icons.person_outline),
                              label: const Text('ملف الطالب'),
                            ),
                          OutlinedButton.icon(
                            onPressed: saving ? null : () => edit(r),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('تعديل'),
                          ),
                          TextButton.icon(
                            onPressed: saving
                                ? null
                                : () => toggleRecord(cubit, r),
                            icon: Icon(
                              r.archived
                                  ? Icons.restore
                                  : Icons.remove_circle_outline,
                            ),
                            label: Text(r.archived ? 'استعادة' : 'إزالة'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (state.hasMore)
            Center(
              child: OutlinedButton(
                onPressed: state.loading ? null : () => cubit.load(more: true),
                child: const Text('تحميل الصفحة التالية'),
              ),
            ),
          const SizedBox(height: 24),
          Text(
            'تم تحميل ${state.records.length} سجلًا',
            style: const TextStyle(color: Colors.white54),
          ),
        ],
      );
    },
  );
}

Future<void> manageRecords(
  BuildContext context,
  String collection, {
  bool allowCreate = true,
}) => showDialog<void>(
  context: context,
  builder: (dialogContext) => Dialog(
    insetPadding: const EdgeInsets.all(12),
    child: SizedBox(
      width: 760,
      height: MediaQuery.sizeOf(dialogContext).height * .9,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'إدارة ${moduleFor(collection).label}',
                    style: Theme.of(dialogContext).textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close),
                  label: const Text('تم'),
                ),
              ],
            ),
          ),
          Expanded(
            child: RecordsPage(
              collection: collection,
              allowCreate: allowCreate,
            ),
          ),
        ],
      ),
    ),
  ),
);
