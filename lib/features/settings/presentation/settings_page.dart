import 'dart:convert';

import 'points_rules_card.dart';
import 'achievement_rules_card.dart';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/async_action.dart';
import '../../reports/data/export_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool negative = false;
  final threshold = TextEditingController(text: '75');
  final absence = TextEditingController(text: '3');
  final homework = TextEditingController(text: '100');
  final decline = TextEditingController(text: '10');
  String? loadError;
  bool loading = true;
  String currentYear = '';
  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    try {
      final repository = GetIt.I<SchoolRepository>();
      final r = await repository.get('settings', 'general');
      final yearId = r?.text('currentYearId') ?? '';
      final year = yearId.isEmpty
          ? null
          : await repository.get('academicYears', yearId);
      if (mounted) {
        setState(() {
          negative = r?.data['allowNegative'] == true;
          threshold.text = (r?.data['attendanceThreshold'] ?? 75).toString();
          absence.text = '${r?.data['absenceThreshold'] ?? 3}';
          homework.text = '${r?.data['homeworkThreshold'] ?? 100}';
          decline.text = '${r?.data['declineThreshold'] ?? 10}';
          loadError = null;
          currentYear = year?.title ?? '';
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          loadError = 'تعذر تحميل الإعدادات. أعد المحاولة قبل الحفظ.';
        });
      }
    }
  }

  @override
  void dispose() {
    threshold.dispose();
    absence.dispose();
    homework.dispose();
    decline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text('الإعدادات', style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 24),
      const PointsRulesCard(),
      const AchievementRulesCard(),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('جينيس • م. حسام عزت'),
              const Text('مدرس البرمجة • الصف الثاني الثانوي • البكالوريا'),
              const SizedBox(height: 12),
              const Text('اللغة: العربية • المظهر: داكن'),
              const Text('لا تُطبّق عقوبات أو مكافآت آلية افتراضيًا.'),
              const SizedBox(height: 12),
              Text(
                currentYear.isEmpty
                    ? 'لم يُحدَّد العام الدراسي الحالي بعد.'
                    : 'العام الدراسي الحالي: $currentYear',
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              SwitchListTile(
                value: negative,
                onChanged: (v) => setState(() => negative = v),
                title: const Text('السماح برصيد سالب في التعديلات اليدوية'),
                subtitle: const Text(
                  'استبدال المكافآت يتطلب رصيدًا كافيًا دائمًا.',
                ),
              ),
              TextField(
                controller: threshold,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'حد تنبيه الحضور (%)',
                ),
              ),
              for (final entry in {
                absence: 'عدد مرات الغياب للتنبيه',
                homework: 'حد تسليم الواجبات %',
                decline: 'حد تراجع آخر اختبارين (نقطة مئوية)',
              }.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextField(
                    controller: entry.key,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: entry.value),
                  ),
                ),
              if (loadError != null) Text(loadError!),
              if (loadError != null)
                TextButton(
                  onPressed: loadSettings,
                  child: const Text('إعادة المحاولة'),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: loading || loadError != null
                    ? null
                    : () => perform(
                        context,
                        () => GetIt.I<SchoolRepository>().command(
                          'saveSettings',
                          {
                            'allowNegative': negative,
                            'absenceThreshold': num.tryParse(absence.text),
                            'homeworkThreshold': num.tryParse(homework.text),
                            'declineThreshold': num.tryParse(decline.text),
                            'attendanceThreshold': num.tryParse(threshold.text),
                          },
                        ),
                      ),
                child: const Text('حفظ القواعد'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 24),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('النسخ الاحتياطي والاستعادة'),
              const SizedBox(height: 12),
              const Text(
                'النسخة تحتوي على بيانات خاصة. احتفظ بها في مكان آمن. الاستعادة المباشرة لقاعدة فارغة فقط، بحد ٤٠٠ سجل، ولا تستبدل بيانات موجودة.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => perform(context, () async {
                      final data = await GetIt.I<SchoolRepository>().backup();
                      await ExportService().download(
                        'genuis-backup.json',
                        jsonEncode(data),
                        'application/json',
                      );
                    }),
                    icon: const Icon(Icons.download),
                    label: const Text('تنزيل نسخة احتياطية'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final file = await openFile(
                        acceptedTypeGroups: [
                          const XTypeGroup(label: 'JSON', extensions: ['json']),
                        ],
                      );
                      if (file == null || !context.mounted) return;
                      if (!await confirm(
                        context,
                        'استعادة النسخة إلى قاعدة فارغة؟ تحقق من مصدر الملف قبل المتابعة.',
                      )) {
                        return;
                      }
                      if (context.mounted) {
                        await perform(context, () async {
                          if (await file.length() > 10 * 1024 * 1024) {
                            throw StateError('الملف أكبر من ١٠ ميجابايت.');
                          }
                          await GetIt.I<SchoolRepository>().restore(
                            jsonDecode(await file.readAsString())
                                as Map<String, dynamic>,
                          );
                        });
                      }
                    },
                    icon: const Icon(Icons.restore),
                    label: const Text('استعادة نسخة'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
