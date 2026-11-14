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
  const RecordsPage({super.key, required this.collection});
  final String collection;
  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey(collection),
    create: (_) =>
        RecordsCubit(GetIt.I<SchoolRepository>(), collection)..load(),
    child: _RecordsBody(module: moduleFor(collection)),
  );
}

class _RecordsBody extends StatefulWidget {
  const _RecordsBody({required this.module});
  final ModuleSpec module;
  @override
  State<_RecordsBody> createState() => _RecordsBodyState();
}

class _RecordsBodyState extends State<_RecordsBody> {
  late String status = students ? 'active' : 'all';
  String query = '';
  bool descending = false;
  bool get students => widget.module.collection == 'students';

  Future<void> edit([SchoolRecord? record]) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => RecordEditor(module: widget.module, record: record),
    );
    if (data != null && mounted) {
      await context.read<RecordsCubit>().save(record?.id, data);
    }
  }

  Future<void> toggleStudent(
    BuildContext context,
    RecordsCubit cubit,
    SchoolRecord record,
  ) async {
    final removing = !record.archived;
    final ok = await confirm(
      context,
      removing
          ? 'إزالة «${record.title}» من المجموعة؟\nسيُحتفظ بسجله ويمكن استعادته لاحقًا.'
          : 'استعادة «${record.title}» إلى المجموعة؟',
      confirmLabel: removing ? 'إزالة' : 'استعادة',
      destructive: removing,
    );
    if (!ok || !context.mounted) return;
    await cubit.save(record.id, {
      ...record.data,
      'status': removing ? 'archived' : 'active',
    });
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
                ? 'أضف بالاسم فقط • أزل بضغطة واحدةحد من القائمة'
                : 'سجلات منظّمة لمتابعة أفضل',
            trailing: FilledButton.icon(
              onPressed: () => edit(),
              icon: const Icon(Icons.add),
              label: Text('إضافة ${widget.module.singular}'),
            ),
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
                    child: Text(students ? 'في المجموعة' : 'نشط'),
                  ),
                  DropdownMenuItem(
                    value: 'archived',
                    child: Text(students ? 'مُزالون' : 'مؤرشف'),
                  ),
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
              icon: students ? Icons.people_outline : Icons.folder_open_outlined,
              title: students ? 'لا طلاب في هذه القائمة' : 'لا توجد سجلات',
              message: students
                  ? 'أضف طالبًا بالاسم فقط، أو غيّر التصفية لعرض المُزالين.'
                  : 'ابدأ بإضافة سجل أو غيّر البحث والتصفية.',
              action: FilledButton.icon(
                onPressed: () => edit(),
                icon: const Icon(Icons.add),
                label: Text('إضافة ${widget.module.singular}'),
              ),
            ),
          for (final r in records)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  leading: CircleAvatar(
                    child: Icon(
                      widget.module.collection == 'students'
                          ? (r.archived
                                ? Icons.person_off_outlined
                                : Icons.person_outline)
                          : (r.archived
                                ? Icons.archive_outlined
                                : Icons.description_outlined),
                    ),
                  ),
                  title: Text(r.title.isEmpty ? r.text('studentId') : r.title),
                  subtitle: Text(
                    [
                      r.text('code'),
                      r.text('date'),
                      r.text('schedule'),
                      if (r.archived)
                        widget.module.collection == 'students'
                            ? 'مُزال من المجموعة'
                            : 'مؤرشف',
                    ].where((s) => s.isNotEmpty).join(' • '),
                  ),
                  onTap: widget.module.collection == 'students'
                      ? () => context.go('/students/${r.id}')
                      : () => edit(r),
                  trailing: widget.module.collection == 'students'
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'تعديل الاسم',
                              onPressed: () => edit(r),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: r.archived
                                  ? 'استعادة الطالب'
                                  : 'إزالة الطالب',
                              onPressed: () => toggleStudent(context, cubit, r),
                              icon: Icon(
                                r.archived
                                    ? Icons.person_add_alt
                                    : Icons.person_remove_outlined,
                                color: r.archived
                                    ? null
                                    : Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        )
                      : PopupMenuButton<String>(
                          onSelected: (action) async {
                            if (action == 'edit') {
                              edit(r);
                              return;
                            }
                            if (action == 'activate') {
                              await perform(
                                context,
                                () => GetIt.I<SchoolRepository>().command(
                                  'activateYear',
                                  {'id': r.id},
                                ),
                              );
                              return;
                            }
                            if (await confirm(
                                  context,
                                  r.archived
                                      ? 'استعادة هذا السجل؟'
                                      : 'أرشفة هذا السجل مع الاحتفاظ بتاريخه؟',
                                ) &&
                                context.mounted) {
                              await cubit.save(r.id, {
                                ...r.data,
                                'status': r.archived ? 'active' : 'archived',
                              });
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('تعديل'),
                            ),
                            PopupMenuItem(
                              value: 'archive',
                              child: Text(r.archived ? 'استعادة' : 'أرشفة'),
                            ),
                            if (widget.module.collection == 'academicYears')
                              const PopupMenuItem(
                                value: 'activate',
                                child: Text('تعيين العام الحالي'),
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
