import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/reference_field.dart';
import '../../records/presentation/records_cubit.dart';
import 'history_cubit.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({
    super.key,
    required this.collection,
    this.student,
    this.embedded = false,
  });
  final String collection;
  final String? student;
  final bool embedded;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => HistoryCubit(GetIt.I<SchoolRepository>(), collection)
      ..student = student
      ..load(),
    child: _HistoryBody(collection: collection, embedded: embedded),
  );
}

class _HistoryBody extends StatelessWidget {
  const _HistoryBody({required this.collection, required this.embedded});
  final String collection;
  final bool embedded;
  @override
  Widget build(BuildContext context) => BlocBuilder<HistoryCubit, RecordsState>(
    builder: (context, state) {
      final cubit = context.read<HistoryCubit>();
      final rows = [...state.records]
        ..sort((a, b) => b.text('createdAt').compareTo(a.text('createdAt')));
      return ListView(
        padding: EdgeInsets.all(embedded ? 0 : 24),
        children: [
          Text(
            collection == 'notifications'
                ? 'التنبيهات'
                : collection == 'pointTransactions'
                ? 'سجل معاملات النقاط'
                : 'سجل النشاط',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 240,
                child: ReferenceField(
                  collection: 'academicYears',
                  label: 'العام الدراسي',
                  required: false,
                  value: cubit.year,
                  onChanged: (v) {
                    cubit.year = v;
                    cubit.load();
                  },
                ),
              ),
              if ([
                'activities',
                'attendanceRecords',
                'examResults',
                'homeworkSubmissions',
                'enrollments',
              ].contains(collection))
                SizedBox(
                  width: 240,
                  child: ReferenceField(
                    collection: 'groups',
                    label: 'المجموعة',
                    required: false,
                    year: cubit.year,
                    value: cubit.group,
                    onChanged: (v) {
                      cubit.group = v;
                      cubit.load();
                    },
                  ),
                ),
              if (!embedded)
                SizedBox(
                  width: 240,
                  child: ReferenceField(
                    collection: 'students',
                    label: 'الطالب',
                    required: false,
                    value: cubit.student,
                    onChanged: (v) {
                      cubit.student = v;
                      cubit.load();
                    },
                  ),
                ),
              if ([
                'activities',
                'notifications',
                'attendanceRecords',
                'examResults',
                'homeworkSubmissions',
                'pointTransactions',
              ].contains(collection))
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String>(
                    initialValue: cubit.type ?? 'all',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'نوع السجل / الحالة',
                    ),
                    items:
                        {
                              'all': 'الكل',
                              ...collection == 'activities'
                                  ? const {
                                      'saveRecord': 'حفظ سجل',
                                      'academic': 'حضور وتقييم',
                                      'points': 'نقاط',
                                      'redeem': 'استبدال مكافأة',
                                      'badge': 'منح شارة',
                                      'settings': 'إعدادات',
                                      'activateYear': 'تغيير العام',
                                      'import': 'استيراد',
                                      'restore': 'استعادة',
                                    }
                                  : collection == 'notifications'
                                  ? const {
                                      'attendance': 'الحضور',
                                      'homework': 'الواجبات',
                                      'upcoming': 'مواعيد قادمة',
                                      'performance': 'تراجع الأداء',
                                      'achievement': 'إنجاز',
                                      'reward': 'أهلية المكافآت',
                                    }
                                  : collection == 'pointTransactions'
                                  ? const {
                                      'manual': 'تعديل يدوي',
                                      'reward': 'استبدال مكافأة',
                                      'reversal': 'عكس معاملة',
                                      'academicRule': 'قاعدة دراسية',
                                    }
                                  : collection == 'homeworkSubmissions'
                                  ? submissionLabels
                                  : attendanceLabels,
                            }.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                    onChanged: (v) {
                      cubit.type = v == 'all' ? null : v;
                      cubit.load();
                    },
                  ),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text(
                  cubit.from == null
                      ? 'تصفية بالتاريخ'
                      : '${cubit.from} — ${cubit.to}',
                ),
                onPressed: () async {
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (range == null) return;
                  cubit.from = range.start.toIso8601String().substring(0, 10);
                  cubit.to = range.end.toIso8601String().substring(0, 10);
                  cubit.load();
                },
              ),
              if (cubit.from != null)
                TextButton(
                  onPressed: () {
                    cubit.from = null;
                    cubit.to = null;
                    cubit.load();
                  },
                  child: const Text('كل التواريخ'),
                ),
              if (collection == 'notifications')
                OutlinedButton(
                  onPressed: () async {
                    await perform(
                      context,
                      () => GetIt.I<SchoolRepository>().command(
                        'refreshNotifications',
                        {},
                      ),
                    );
                    await cubit.load();
                  },
                  child: const Text('تحديث التنبيهات'),
                ),
              IconButton(
                onPressed: () => cubit.load(),
                icon: const Icon(Icons.refresh),
                tooltip: 'تحديث',
              ),
            ],
          ),
          if (state.loading) const LinearProgressIndicator(),
          if (state.error != null) Text(state.error!),
          if (rows.isEmpty && !state.loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('لا توجد سجلات حتى الآن.'),
            ),
          for (final r in rows)
            Card(
              child: ListTile(
                leading: Icon(
                  collection == 'notifications'
                      ? Icons.notifications_none
                      : Icons.history,
                ),
                title: Text(
                  r.text('description').isNotEmpty
                      ? r.text('description')
                      : r.text('reason').isNotEmpty
                      ? r.text('reason')
                      : r.title.isNotEmpty
                      ? r.title
                      : (attendanceLabels[r.text('status')] ??
                            submissionLabels[r.text('status')] ??
                            'سجل الطالب'),
                ),
                subtitle: SelectableText(
                  '${r.text('createdAt')}\n${r.id}\n${r.data['score'] != null ? 'الدرجة: ${r.number('score')} / ${r.number('maxScore')} • ' : ''}${r.data['balance'] != null ? 'الرصيد: ${r.number('balance')} • ' : ''}${r.data['notes'] ?? ''}${r.data['amount'] != null ? ' • ${r.number('amount')} نقطة' : ''}',
                ),
                trailing: collection == 'notifications'
                    ? IconButton(
                        tooltip: 'تحديد كمقروء',
                        onPressed: r.data['read'] == true
                            ? null
                            : () async {
                                await perform(
                                  context,
                                  () => GetIt.I<SchoolRepository>().command(
                                    'markNotificationRead',
                                    {'id': r.id},
                                  ),
                                );
                                await cubit.load();
                              },
                        icon: Icon(
                          r.data['read'] == true ? Icons.done_all : Icons.done,
                        ),
                      )
                    : IconButton(
                        tooltip: 'نسخ معرّف السجل',
                        onPressed: () =>
                            Clipboard.setData(ClipboardData(text: r.id)),
                        icon: const Icon(Icons.copy_outlined),
                      ),
              ),
            ),
          if (state.hasMore)
            TextButton(
              onPressed: () => cubit.load(more: true),
              child: const Text('متابعة البحث في السجلات التالية'),
            ),
        ],
      );
    },
  );
}
