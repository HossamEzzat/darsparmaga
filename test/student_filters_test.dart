import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/features/reports/data/student_filters.dart';

void main() {
  final students = [
    {
      'studentId': 'a',
      'name': 'علي',
      'code': '1',
      'status': 'active',
      'balance': 10,
      'examAverage': null,
      'absent': 1,
    },
    {
      'studentId': 'b',
      'name': 'عمر',
      'code': '2',
      'status': 'active',
      'balance': 30,
      'examAverage': 90,
      'absent': 0,
    },
    {
      'studentId': 'c',
      'name': 'آدم',
      'code': '3',
      'status': 'archived',
      'balance': 20,
      'examAverage': 75,
      'absent': 2,
    },
  ];
  test('combined student filters honor missing grades, status, points and attendance', () {
    expect(const StudentFilters(minExam: 0).apply(students).length, 2);
    expect(
      const StudentFilters(
        status: 'active',
        minPoints: 20,
        minExam: 80,
      ).apply(students).single['studentId'],
      'b',
    );
    expect(
      const StudentFilters(
        attendanceStatus: 'absent',
        status: 'active',
      ).apply(students).single['studentId'],
      'a',
    );
    expect(
      const StudentFilters(query: '3').apply(students).single['studentId'],
      'c',
    );
    expect(
      const StudentFilters(sort: 'balance').apply(students).first['studentId'],
      'b',
    );
    expect(
      () => const StudentFilters(minPoints: 30, maxPoints: 10).apply(students),
      throwsStateError,
    );
  });
}
