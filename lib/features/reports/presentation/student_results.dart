import 'package:flutter/material.dart';

import '../../../core/widgets/async_action.dart';
import '../data/student_filters.dart';
import '../data/export_service.dart';

class StudentResults extends StatefulWidget {
  const StudentResults({super.key, required this.report});
  final Map<String, dynamic> report;
  @override
  State<StudentResults> createState() => _StudentResultsState();
}

class _StudentResultsState extends State<StudentResults> {
  final query = TextEditingController(),
      minPoints = TextEditingController(),
      maxPoints = TextEditingController(),
      minExam = TextEditingController(),
      maxExam = TextEditingController();
  String status = 'all', attendance = 'all', sort = 'name';
  int page = 0;
  @override
  void dispose() {
    for (final c in [query, minPoints, maxPoints, minExam, maxExam]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StudentResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report != widget.report) page = 0;
  }

  void change() => setState(() => page = 0);
  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> rows = [];
    String? error;
    try {
      for (final c in [minPoints, maxPoints, minExam, maxExam]) {
        if (c.text.isNotEmpty &&
            (num.tryParse(c.text) == null || !num.parse(c.text).isFinite)) {
          throw StateError('أدخل نطاقًا رقميًا صالحًا');
        }
      }
      rows = StudentFilters(
        query: query.text,
        status: status,
        attendanceStatus: attendance,
        minPoints: num.tryParse(minPoints.text),
        maxPoints: num.tryParse(maxPoints.text),
        minExam: num.tryParse(minExam.text),
        maxExam: num.tryParse(maxExam.text),
        sort: sort,
      ).apply(widget.report['students'] as List);
    } on StateError catch (e) {
      error = e.message;
    }
    final export = {
      ...widget.report,
      'students': rows,
      'filterDescription':
          'الاسم: ${query.text} • الحالة: ${status == 'all'
              ? 'الكل'
              : status == 'active'
              ? 'نشط'
              : 'مؤرشف'} • نطاق النقاط: ${minPoints.text} إلى ${maxPoints.text} • نطاق الدرجة: ${minExam.text} إلى ${maxExam.text}',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'بحث الأداء التفصيلي',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'المرشحات التالية تخص قائمة الطلاب وتصديرها، داخل العام والمجموعة والفترة المعروضة.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: query,
              onChanged: (_) => change(),
              decoration: const InputDecoration(
                labelText: 'اسم الطالب أو الكود',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final entry in {
                  minPoints: 'أقل رصيد',
                  maxPoints: 'أعلى رصيد',
                  minExam: 'أقل متوسط %',
                  maxExam: 'أعلى متوسط %',
                }.entries)
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: entry.key,
                      onChanged: (_) => change(),
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      ),
                      decoration: InputDecoration(labelText: entry.value),
                    ),
                  ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    initialValue: status,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'حالة الطالب'),
                    items:
                        const {
                              'all': 'الكل',
                              'active': 'نشط',
                              'archived': 'مؤرشف',
                            }.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                    onChanged: (v) {
                      status = v!;
                      change();
                    },
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    initialValue: attendance,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'له سجل حضور بالحالة',
                    ),
                    items:
                        const {
                              'all': 'الكل',
                              'present': 'حاضر',
                              'absent': 'غائب',
                              'late': 'متأخر',
                              'excused': 'معذور',
                            }.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                    onChanged: (v) {
                      attendance = v!;
                      change();
                    },
                  ),
                ),
                SizedBox(
                  width: 190,
                  child: DropdownButtonFormField<String>(
                    initialValue: sort,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'الترتيب'),
                    items:
                        const {
                              'name': 'الاسم',
                              'balance': 'الأعلى نقاطًا',
                              'examAverage': 'الأعلى درجات',
                              'attendance': 'الأعلى حضورًا',
                            }.entries
                            .map(
                              (e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                            )
                            .toList(),
                    onChanged: (v) {
                      sort = v!;
                      change();
                    },
                  ),
                ),
              ],
            ),
            if (error != null) Text(error),
            const SizedBox(height: 16),
            Text('عدد النتائج: ${rows.length}'),
            for (final s in rows.skip(page * 25).take(25))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${s['name']} • ${s['code']}'),
                subtitle: Text(
                  'الحضور: ${s['attendance'] ?? '—'}٪ • الاختبارات: ${s['examAverage'] ?? '—'}٪\nالرصيد: ${s['balance']} • الواجبات: ${s['homework'] ?? '—'}٪',
                ),
              ),
            Wrap(
              spacing: 12,
              children: [
                TextButton(
                  onPressed: page == 0 ? null : () => setState(() => page--),
                  child: const Text('السابق'),
                ),
                TextButton(
                  onPressed: (page + 1) * 25 >= rows.length
                      ? null
                      : () => setState(() => page++),
                  child: const Text('التالي'),
                ),
                OutlinedButton(
                  onPressed: error != null
                      ? null
                      : () => perform(
                          context,
                          () => ExportService().reportCsv(export),
                        ),
                  child: const Text('تصدير النتائج CSV'),
                ),
                OutlinedButton(
                  onPressed: error != null
                      ? null
                      : () => perform(
                          context,
                          () => ExportService().reportPdf(export),
                        ),
                  child: const Text('طباعة النتائج'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
