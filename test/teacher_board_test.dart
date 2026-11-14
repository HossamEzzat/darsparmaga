import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/core/domain/school_engine.dart';

void main() {
  test('payment is full month when attendance exceeds half the sessions', () {
    final engine = SchoolEngine()..prepareCohort();
    final year = engine.read('settings', 'general')!['currentYearId'] as String;
    final group = engine.read('settings', 'general')!['currentGroupId'] as String;
    final student = engine.saveRecord('students', null, {
      'name': 'أحمد',
      'code': 'A1',
      'enrollmentDate': '2026-11-01',
    })['id'] as String;
    engine.prepareCohort();
    for (var day = 1; day <= 4; day++) {
      final date = '2026-11-0$day';
      final session = engine.saveRecord('sessions', null, {
        'title': 'حصة $day',
        'academicYearId': year,
        'groupId': group,
        'date': date,
        'startTime': '10:00',
        'endTime': '11:00',
      })['id'] as String;
      engine.dispatch('saveAcademicRecords', {
        'mode': 'attendance',
        'sourceCollection': 'sessions',
        'sourceId': session,
        'rows': [
          {
            'studentId': student,
            'status': day <= 3 ? 'present' : 'absent',
          },
        ],
      });
    }
    final board = engine.query('teacherBoard', {'month': '2026-11'});
    final row = (board['students'] as List).cast<Map>().single;
    expect(row['payment'], 'شهر كامل');
    expect(board['fullMonthCount'], 1);
    expect(board['activeStudents'], 1);
  });

  test('payment is half month when attendance is not above half', () {
    final engine = SchoolEngine()..prepareCohort();
    final year = engine.read('settings', 'general')!['currentYearId'] as String;
    final group = engine.read('settings', 'general')!['currentGroupId'] as String;
    final student = engine.saveRecord('students', null, {
      'name': 'سارة',
      'code': 'S1',
      'enrollmentDate': '2026-11-01',
    })['id'] as String;
    engine.prepareCohort();
    for (var day = 1; day <= 4; day++) {
      final date = '2026-11-0$day';
      final session = engine.saveRecord('sessions', null, {
        'title': 'حصة $day',
        'academicYearId': year,
        'groupId': group,
        'date': date,
        'startTime': '10:00',
        'endTime': '11:00',
      })['id'] as String;
      engine.dispatch('saveAcademicRecords', {
        'mode': 'attendance',
        'sourceCollection': 'sessions',
        'sourceId': session,
        'rows': [
          {
            'studentId': student,
            'status': day == 1 ? 'present' : 'absent',
          },
        ],
      });
    }
    final board = engine.query('teacherBoard', {'month': '2026-11'});
    final row = (board['students'] as List).cast<Map>().single;
    expect(row['payment'], 'نص شهر');
  });
}
