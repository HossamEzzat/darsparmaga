import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:darsparmaga/core/domain/record.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/features/students/data/student_report.dart';
import 'package:darsparmaga/features/reports/data/export_service.dart';

class Repository extends Mock implements SchoolRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Repository repo;
  setUp(() {
    repo = Repository();
    when(() => repo.get(any(), any())).thenAnswer(
      (call) async => SchoolRecord(
        id: call.positionalArguments[1] as String,
        collection: call.positionalArguments[0] as String,
        data: {'name': 'اسم عربي'},
      ),
    );
    when(
      () => repo.list(
        any(),
        year: 'y',
        student: 's',
        afterId: any(named: 'afterId'),
        limit: 200,
      ),
    ).thenAnswer((_) async => const RecordPage([], false));
  });
  test(
    'loads later pages and resolves rewards in selected student/year scope',
    () async {
      when(
        () => repo.list(
          'rewardRedemptions',
          year: 'y',
          student: 's',
          afterId: null,
          limit: 200,
        ),
      ).thenAnswer(
        (_) async => const RecordPage([
          SchoolRecord(
            id: 'a',
            collection: 'rewardRedemptions',
            data: {'rewardId': 'r', 'cost': 20},
          ),
        ], true),
      );
      when(
        () => repo.list(
          'rewardRedemptions',
          year: 'y',
          student: 's',
          afterId: 'a',
          limit: 200,
        ),
      ).thenAnswer(
        (_) async => const RecordPage([
          SchoolRecord(
            id: 'b',
            collection: 'rewardRedemptions',
            data: {'rewardId': 'r', 'cost': 30},
          ),
        ], false),
      );
      final report = await StudentReportService(repo).load('s', 'y');
      expect(report.sections['المكافآت']!.length, 2);
      expect(report.sections['المكافآت']!.last, [
        '',
        'اسم عربي',
        'التكلفة: 30',
      ]);
      verify(() => repo.get('rewards', 'r')).called(1);
    },
  );
  test(
    'rejects repeated pagination instead of exporting incomplete data',
    () async {
      when(
        () => repo.list(
          'attendanceRecords',
          year: 'y',
          student: 's',
          afterId: any(named: 'afterId'),
          limit: 200,
        ),
      ).thenAnswer(
        (_) async => const RecordPage([
          SchoolRecord(id: 'a', collection: 'attendanceRecords'),
        ], true),
      );
      await expectLater(
        StudentReportService(repo).load('s', 'y'),
        throwsStateError,
      );
    },
  );
  test(
    'individual Arabic PDF includes empty sections and paginated detail rows',
    () async {
      final report = StudentReport('طالب', 'عام', '2026-11-12', {
        'الشارات': [],
        'المكافآت': List.generate(
          100,
          (i) => ['2026-11-12', 'مكافأة $i', 'التكلفة: ٢٠'],
        ),
      });
      final bytes = await ExportService().buildStudentPdf(report);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(bytes.length, greaterThan(10000));
    },
  );
}
