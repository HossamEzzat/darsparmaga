import '../../../core/domain/catalog.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/school_repository.dart';

class StudentReport {
  const StudentReport(
    this.name,
    this.year,
    this.generatedAt,
    this.sections, {
    this.dateRange = '',
  });
  final String name, year, generatedAt, dateRange;
  final Map<String, List<List<String>>> sections;
}

/// Loads every page before offering export; never silently truncates a report.
class StudentReportService {
  StudentReportService(this.repo);
  final SchoolRepository repo;

  Future<StudentReport> load(String studentId, String yearId) async {
    final student = await repo.get('students', studentId);
    final year = await repo.get('academicYears', yearId);
    if (student == null || year == null) {
      throw StateError('الطالب أو العام الدراسي غير موجود.');
    }
    final sections = <String, List<List<String>>>{};
    final names = <String, String>{};
    Future<String> name(String collection, String id) async {
      if (id.isEmpty) return '—';
      final key = '$collection/$id';
      return names[key] ??=
          (await repo.get(collection, id))?.title ?? 'سجل غير متاح';
    }

    const collections = {
      'attendanceRecords': 'الحضور',
      'examResults': 'الاختبارات',
      'homeworkSubmissions': 'الواجبات',
      'pointBalances': 'رصيد النقاط',
      'pointTransactions': 'معاملات النقاط',
      'studentBadges': 'الشارات',
      'rewardRedemptions': 'المكافآت',
    };
    for (final entry in collections.entries) {
      final records = <SchoolRecord>[];
      final seen = <String>{};
      String? cursor;
      while (true) {
        final page = await repo.list(
          entry.key,
          year: yearId,
          student: studentId,
          afterId: cursor,
          limit: 200,
        );
        for (final record in page.records) {
          if (!seen.add(record.id)) {
            throw StateError(
              'تغيرت البيانات أثناء التحميل. أعد إنشاء التقرير.',
            );
          }
          records.add(record);
        }
        if (records.length > 5000) {
          throw StateError('تجاوز التقرير حد ٥٠٠٠ سجل للقسم الواحد.');
        }
        if (!page.hasMore) break;
        if (page.records.isEmpty) throw StateError('تعذر استكمال التقرير.');
        cursor = page.records.last.id;
      }
      final rows = <List<String>>[];
      for (final r in records) {
        var label = r.text('name');
        if (entry.key == 'attendanceRecords' ||
            entry.key == 'examResults' ||
            entry.key == 'homeworkSubmissions') {
          final source = {
            'attendanceRecords': 'sessions',
            'examResults': 'exams',
            'homeworkSubmissions': 'homework',
          }[entry.key]!;
          label = await name(source, r.text('sourceId'));
        } else if (entry.key == 'rewardRedemptions') {
          label = await name('rewards', r.text('rewardId'));
        } else if (entry.key == 'pointTransactions') {
          label = r.text('reason');
        } else if (entry.key == 'pointBalances') {
          label =
              'الرصيد: ${r.number('balance')} • المكتسب: ${r.number('earned')} • المخصوم: ${r.number('deducted')}';
        }
        final status =
            (entry.key == 'homeworkSubmissions'
                ? submissionLabels
                : attendanceLabels)[r.text('status')] ??
            '';
        final details = [
          if (status.isNotEmpty) status,
          if (r.data['score'] != null)
            'درجة الواجب: ${r.number('score')} / ${r.number('maxScore')}',
          if (r.data['formScore'] != null)
            'شكل الواجب: ${r.number('formScore')} / ${r.number('maxScore')}',
          if (r.data['amount'] != null) 'النقاط: ${r.number('amount')}',
          if (r.data['cost'] != null) 'التكلفة: ${r.number('cost')}',
          if (r.text('notes').isNotEmpty) r.text('notes'),
        ].join(' • ');
        rows.add([
          r.text('date').isNotEmpty ? r.text('date') : r.text('createdAt'),
          label,
          details,
        ]);
      }
      sections[entry.value] = rows;
    }
    final summary = <List<String>>[];
    if (year.text('startDate').isNotEmpty && year.text('endDate').isNotEmpty) {
      final report = await repo.report(
        yearId,
        year.text('startDate'),
        year.text('endDate'),
      );
      final students = (report['students'] as List).where(
        (r) => r['studentId'] == studentId,
      );
      if (students.isNotEmpty) {
        final row = students.first as Map;
        for (final entry in const {
          'evaluationGrade': 'التقييم الإجمالي %',
          'attendanceGrade': 'درجة الحضور %',
          'homeworkGrade': 'درجة الواجب %',
          'formGrade': 'درجة شكل الواجب %',
          'examGrade': 'درجة الامتحان %',
          'attendance': 'نسبة الحضور %',
          'absent': 'عدد الغياب',
          'late': 'عدد التأخر',
          'examAverage': 'متوسط الاختبارات %',
          'homework': 'تسليم الواجب %',
          'earned': 'النقاط المكتسبة',
          'deducted': 'النقاط المخصومة',
          'balance': 'رصيد النقاط',
        }.entries) {
          final value = row[entry.key];
          summary.add([
            '',
            entry.value,
            value == null
                ? 'لا توجد بيانات'
                : value is num
                ? value.toStringAsFixed(value == value.roundToDouble() ? 0 : 1)
                : '$value',
          ]);
        }
        final ranking = (report['rankingChanges'] as List? ?? []).where(
          (r) => r['studentId'] == studentId,
        );
        if (ranking.isNotEmpty) {
          summary.add(['', 'المركز بنهاية العام', '${ranking.first['rank']}']);
        }
        final performance = (report['performance'] as List? ?? []).where(
          (r) => r['studentId'] == studentId,
        );
        if (performance.isNotEmpty) {
          summary.add([
            '',
            'فرق آخر اختبارين (نقطة مئوية)',
            '${performance.first['examChange'] ?? 'يلزم اختباران على الأقل'}',
          ]);
        }
      }
    }
    return StudentReport(
      '${student.title} • ${student.text('code')}',
      year.title,
      DateTime.now().toIso8601String(),
      {'ملخص الأداء': summary, ...sections},
      dateRange: '${year.text('startDate')} — ${year.text('endDate')}',
    );
  }
}
