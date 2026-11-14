import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/record.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/utils/errors.dart';
import '../../activity/presentation/history_page.dart';
import '../../../core/widgets/reference_field.dart';
import '../../reports/data/export_service.dart';
import '../data/student_report.dart';

class StudentState {
  const StudentState({this.student, this.error, this.busy = false});
  final SchoolRecord? student;
  final String? error;
  final bool busy;
}

class StudentCubit extends Cubit<StudentState> {
  StudentCubit(this.repo) : super(const StudentState());
  final SchoolRepository repo;
  Future<void> load(String id) async {
    emit(const StudentState(busy: true));
    try {
      final student = await repo.get('students', id);
      if (!isClosed) {
        emit(
          StudentState(
            student: student,
            error: student == null ? 'الطالب غير موجود' : null,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) emit(StudentState(error: friendlyError(e)));
    }
  }
}

class StudentProfile extends StatelessWidget {
  const StudentProfile({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => StudentCubit(GetIt.I<SchoolRepository>())..load(id),
    child: _ProfileBody(id: id),
  );
}

class _ProfileBody extends StatefulWidget {
  const _ProfileBody({required this.id});
  final String id;
  @override
  State<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<_ProfileBody> {
  String collection = 'activities';
  String? reportYear;
  StudentReport? studentReport;
  bool exporting = false;
  String? exportError;

  Future<void> export(bool? pdf) async {
    if (reportYear == null || exporting) return;
    setState(() {
      exporting = true;
      exportError = null;
    });
    try {
      final report = await StudentReportService(GetIt.I<SchoolRepository>())
          .load(widget.id, reportYear!);
      if (!mounted) return;
      setState(() => studentReport = report);
      if (pdf == null) return;
      final exporter = ExportService();
      if (pdf) {
        await exporter.studentPdf(report);
      } else {
        await exporter.studentCsv(report);
      }
    } catch (e) {
      if (mounted) setState(() => exportError = friendlyError(e));
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<StudentCubit, StudentState>(
    builder: (context, state) => ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (state.busy) const LinearProgressIndicator(),
        if (state.error != null) Text(state.error!),
        Text(
          state.student?.title ?? 'ملف الطالب',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        const Text('صورة متكاملة لمسيرة الطالب الدراسية'),
        const SizedBox(height: 24),
        if (state.student != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Wrap(
                spacing: 32,
                runSpacing: 16,
                children: [
                  for (final field in moduleFor('students').fields)
                    SizedBox(
                      width: 230,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            field.label,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          SelectableText(
                            state.student!.text(field.key).isEmpty
                                ? '—'
                                : state.student!.text(field.key),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        const Text('تقرير الطالب الكامل للعام الدراسي'),
        const SizedBox(height: 12),
        ReferenceField(
          collection: 'academicYears',
          label: 'عام التقرير',
          value: reportYear,
          onChanged: exporting
              ? (_) {}
              : (v) => setState(() {
                  reportYear = v;
                  studentReport = null;
                }),
        ),
        Wrap(
          spacing: 12,
          children: [
            FilledButton(
              onPressed: exporting || reportYear == null
                  ? null
                  : () => export(null),
              child: const Text('عرض ملخص الأداء'),
            ),
            OutlinedButton.icon(
              onPressed: exporting || reportYear == null
                  ? null
                  : () => export(true),
              icon: const Icon(Icons.print_outlined),
              label: const Text('طباعة / PDF'),
            ),
            OutlinedButton.icon(
              onPressed: exporting || reportYear == null
                  ? null
                  : () => export(false),
              icon: const Icon(Icons.download_outlined),
              label: const Text('تصدير CSV'),
            ),
          ],
        ),
        if (studentReport != null) ...[
          Text('ملخص ${studentReport!.year}'),
          for (final row
              in studentReport!.sections['ملخص الأداء'] ?? <List<String>>[])
            ListTile(title: Text(row[1]), trailing: Text(row[2])),
        ],
        if (exporting) const LinearProgressIndicator(),
        if (exportError != null) Text(exportError!),
        const SizedBox(height: 24),
        DropdownButton<String>(
          value: collection,
          isExpanded: true,
          items:
              const {
                    'activities': 'الخط الزمني',
                    'attendanceRecords': 'الحضور',
                    'examResults': 'الاختبارات',
                    'homeworkSubmissions': 'الواجبات',
                    'pointTransactions': 'معاملات النقاط',
                    'pointBalances': 'رصيد النقاط',
                    'studentBadges': 'الشارات',
                    'rewardRedemptions': 'المكافآت',
                    'enrollments': 'عضوية المجموعات',
                  }.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
          onChanged: (v) => setState(() => collection = v!),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 600,
          child: HistoryPage(
            key: ValueKey(collection),
            collection: collection,
            student: widget.id,
            embedded: true,
          ),
        ),
      ],
    ),
  );
}
