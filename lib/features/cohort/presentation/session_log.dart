import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/catalog.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../records/presentation/record_editor.dart';

class SessionLogPage extends StatefulWidget {
  const SessionLogPage({super.key});
  @override
  State<SessionLogPage> createState() => _SessionLogPageState();
}

class _SessionLogPageState extends State<SessionLogPage> {
  Map<String, dynamic>? data;
  String? error;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repo = GetIt.I<SchoolRepository>();
      await repo.command('prepareCohort', {});
      final log = await repo.query('sessionLog', {});
      if (!mounted) return;
      setState(() {
        data = log;
        busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = friendlyError(e);
        busy = false;
      });
    }
  }

  Future<void> createSession() async {
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const QuickSessionDialog(),
    );
    if (created == null || !mounted) return;
    final id = 'session_${DateTime.now().microsecondsSinceEpoch}';
    final ok = await perform(
      context,
      () => GetIt.I<SchoolRepository>().save('sessions', id, {
        'title': created['title'],
        'date': created['date'],
        'startTime': '09:00',
        'endTime': '10:00',
      }),
    );
    if (ok && mounted) context.go('/attendance?source=$id');
  }

  Future<void> editSession(String id) async {
    final repo = GetIt.I<SchoolRepository>();
    final record = await repo.get('sessions', id);
    if (record == null || !mounted) return;
    final value = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) =>
          RecordEditor(module: moduleFor('sessions'), record: record),
    );
    if (value == null || !mounted) return;
    final ok = await perform(context, () => repo.save('sessions', id, value));
    if (ok) await load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = (data?['rows'] as List?)?.cast<Map>() ?? const [];
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PageHeader(
                    title: 'سجل الحصص',
                    subtitle:
                        'كل حصة محفوظة. اضغط أي حصة لمراجعة حضورها في أي وقت.',
                  ),
                  FilledButton.icon(
                    onPressed: busy ? null : createSession,
                    icon: const Icon(Icons.add),
                    label: const Text('حصة جديدة'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    attendanceMonthRule,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  if (busy && data == null) const LoadingBlock(),
                  if (error != null) ErrorBlock(message: error!, onRetry: load),
                  if (data != null && rows.isEmpty)
                    const EmptyState(
                      icon: Icons.event_note_outlined,
                      title: 'لا حصص بعد',
                      message: 'أنشئ حصة اليوم، ثم حدّد من حضر ومن غاب.',
                    ),
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(
                            16,
                            8,
                            4,
                            8,
                          ),
                          title: Text(
                            '${row['title']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${arabicDayLabel('${row['date']}')}\n'
                            'حضر ${row['present']} • غاب ${row['absent']}'
                            '${(row['unrecorded'] as num? ?? 0) > 0 ? ' • لم يُسجّل ${row['unrecorded']}' : ''}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            tooltip: 'تعديل اسم الحصة',
                            onPressed: () => editSession('${row['id']}'),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          onTap: () =>
                              context.go('/attendance?source=${row['id']}'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QuickSessionDialog extends StatefulWidget {
  const QuickSessionDialog({super.key});
  @override
  State<QuickSessionDialog> createState() => _QuickSessionDialogState();
}

class _QuickSessionDialogState extends State<QuickSessionDialog> {
  late String day;
  late final TextEditingController title;
  String? autoTitle;

  @override
  void initState() {
    super.initState();
    day = cairoToday();
    autoTitle = 'حصة $day';
    title = TextEditingController(text: autoTitle);
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  Future<void> pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(day) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final next =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() {
      if (title.text.trim() == autoTitle) {
        title.text = 'حصة $next';
      }
      day = next;
      autoTitle = 'حصة $next';
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('حصة جديدة'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('الاسم والتاريخ يكفيان. بعدها تسجّل الحضور مباشرة.'),
        const SizedBox(height: 16),
        TextFormField(
          controller: title,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'اسم الحصة'),
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: pickDay,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(arabicDayLabel(day)),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: title.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, {
                'title': title.text.trim(),
                'date': day,
              }),
        child: const Text('إنشاء وأخذ الحضور'),
      ),
    ],
  );
}
