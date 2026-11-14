import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/async_action.dart';
import '../../reports/data/export_service.dart';

class CohortSettings extends StatefulWidget {
  const CohortSettings({super.key});
  @override
  State<CohortSettings> createState() => _CohortSettingsState();
}

class _CohortSettingsState extends State<CohortSettings> {
  bool busy = false;
  final repo = GetIt.I<SchoolRepository>();

  Future<void> backup() async {
    await perform(
      context,
      () async => ExportService().download(
        'genuis-${DateTime.now().toIso8601String().substring(0, 10)}.json',
        jsonEncode(await repo.backup()),
        'application/json',
      ),
    );
  }

  Future<void> reset() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (_) => const _ResetCohortDialog(),
    );
    if (approved != true || !mounted) return;
    setState(() => busy = true);
    final ok = await perform(
      context,
      () => repo.command('startNewCohort', {'confirmation': 'حذف الدفعة'}),
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        'الإعدادات والنسخ',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 20),
      const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('مجموعتي • الصف الثاني الثانوي'),
              Text('برمجة بكالوريا • امتحان واحد في نهاية الدفعة'),
              SizedBox(height: 12),
              Text('حساب واحد مشترك • التخزين على Firestore'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'نسخة احتياطية',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'نزّل نسخة دوريًا. الاستعادة تُكتب إلى السجل المشترك.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: busy ? null : backup,
                icon: const Icon(Icons.download),
                label: const Text('تنزيل نسخة احتياطية'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        final file = await openFile(
                          acceptedTypeGroups: [
                            const XTypeGroup(
                              label: 'نسخة احتياطية',
                              extensions: ['json'],
                            ),
                          ],
                        );
                        if (file == null || !context.mounted) return;
                        if (!await confirm(
                              context,
                              'استعادة النسخة إلى السجل المشترك؟',
                            ) ||
                            !context.mounted) {
                          return;
                        }
                        await perform(context, () async {
                          if (await file.length() > 10 * 1024 * 1024) {
                            throw StateError('الملف أكبر من ١٠ ميجابايت');
                          }
                          await repo.restore(
                            Map<String, dynamic>.from(
                              jsonDecode(await file.readAsString()) as Map,
                            ),
                          );
                        });
                      },
                icon: const Icon(Icons.restore),
                label: const Text('استعادة نسخة'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'عند انتهاء الدفعة',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'امسح الدفعة الحالية من السجل المشترك وابدأ قائمة طلاب جديدة.',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: busy ? null : reset,
                icon: const Icon(Icons.restart_alt),
                label: const Text('بدء دفعة جديدة'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _ResetCohortDialog extends StatefulWidget {
  const _ResetCohortDialog();
  @override
  State<_ResetCohortDialog> createState() => _ResetCohortDialogState();
}

class _ResetCohortDialogState extends State<_ResetCohortDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('بدء دفعة جديدة'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ستُحذف بيانات الطلاب والحضور والواجبات والدرجات والنقاط من السجل المشترك على كل أجهزتك. احتفظ بنسخة احتياطية أولًا إن أردت الرجوع إليها.',
          ),
          const SizedBox(height: 20),
          TextField(
            controller: controller,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'للتأكيد اكتب: حذف الدفعة',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('الاحتفاظ بالدفعة'),
      ),
      FilledButton(
        onPressed: controller.text == 'حذف الدفعة'
            ? () => Navigator.pop(context, true)
            : null,
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
        child: const Text('حذف الدفعة والبدء من جديد'),
      ),
    ],
  );
}
