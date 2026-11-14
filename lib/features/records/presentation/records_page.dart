import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/catalog.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/reference_field.dart';
import '../../reports/data/export_service.dart';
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
  String query = '', status = 'all';
  bool descending = false;
  Future<void> edit([SchoolRecord? record]) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => RecordEditor(module: widget.module, record: record),
    );
    if (data != null && mounted) {
      await context.read<RecordsCubit>().save(record?.id, data);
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
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 16,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.module.label,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Text(
                    'سجلات منظّمة لمتابعة أفضل',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: () => edit(),
                icon: const Icon(Icons.add),
                label: Text('إضافة ${widget.module.singular}'),
              ),
            ],
          ),
          const SizedBox(height: 24),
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
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('كل الحالات')),
                  DropdownMenuItem(value: 'active', child: Text('نشط')),
                  DropdownMenuItem(value: 'archived', child: Text('مؤرشف')),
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
              OutlinedButton.icon(
                onPressed: () => perform(
                  context,
                  () async => ExportService().csvRecords(
                    widget.module,
                    await cubit.exportRecords(
                      query: query,
                      status: status,
                      descending: descending,
                    ),
                  ),
                ),
                icon: const Icon(Icons.download_outlined),
                label: const Text('تصدير كل النتائج'),
              ),
              if (widget.module.collection == 'students')
                OutlinedButton.icon(
                  onPressed: () => perform(context, () async {
                    final rows = await ExportService().importStudents();
                    if (rows != null) {
                      await GetIt.I<SchoolRepository>().command(
                        'importStudents',
                        {'rows': rows},
                      );
                      await cubit.load();
                    }
                  }),
                  icon: const Icon(Icons.upload_outlined),
                  label: const Text('استيراد الطلاب'),
                ),
              if (widget.module.fields.any((f) => f.key == 'academicYearId'))
                SizedBox(
                  width: 260,
                  child: ReferenceField(
                    collection: 'academicYears',
                    label: 'تصفية بالعام',
                    required: false,
                    value: cubit.year,
                    onChanged: (v) {
                      cubit.year = v;
                      cubit.load();
                    },
                  ),
                ),
              if (cubit.year != null)
                TextButton(
                  onPressed: () {
                    cubit.year = null;
                    cubit.load();
                  },
                  child: const Text('إزالة التصفية'),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (state.loading) const LinearProgressIndicator(),
          if (records.isEmpty && !state.loading)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Column(
                children: [
                  Icon(
                    Icons.folder_open_outlined,
                    size: 54,
                    color: Colors.white38,
                  ),
                  SizedBox(height: 16),
                  Text('لا توجد سجلات لعرضها'),
                  Text(
                    'ابدأ بإضافة سجل أو غيّر البحث والتصفية.',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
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
                      r.archived
                          ? Icons.archive_outlined
                          : Icons.description_outlined,
                    ),
                  ),
                  title: Text(r.title.isEmpty ? r.text('studentId') : r.title),
                  subtitle: Text(
                    [
                      r.text('code'),
                      r.text('date'),
                      r.text('schedule'),
                      if (r.archived) 'مؤرشف',
                    ].where((s) => s.isNotEmpty).join(' • '),
                  ),
                  onTap: widget.module.collection == 'students'
                      ? () => context.go('/students/${r.id}')
                      : () => edit(r),
                  trailing: PopupMenuButton<String>(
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
                      const PopupMenuItem(value: 'edit', child: Text('تعديل')),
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
