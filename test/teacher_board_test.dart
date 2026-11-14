import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/core/domain/school_engine.dart';

void main() {
  test('payment is full month when attendance exceeds half the sessions', () {
    final engine = SchoolEngine()..prepareCohort();
    final year = engine.read('settings', 'general')!['currentYearId'] as String;
    final group =
        engine.read('settings', 'general')!['currentGroupId'] as String;
    final student =
        engine.saveRecord('students', null, {
              'name': 'أحمد',
              'code': 'A1',
              'enrollmentDate': '2026-11-01',
            })['id']
            as String;
    engine.prepareCohort();
    for (var day = 1; day <= 4; day++) {
      final date = '2026-11-0$day';
      final session =
          engine.saveRecord('sessions', null, {
                'title': 'حصة $day',
                'academicYearId': year,
                'groupId': group,
                'date': date,
                'startTime': '10:00',
                'endTime': '11:00',
              })['id']
              as String;
      engine.dispatch('saveAcademicRecords', {
        'mode': 'attendance',
        'sourceCollection': 'sessions',
        'sourceId': session,
        'rows': [
          {'studentId': student, 'status': day <= 3 ? 'present' : 'absent'},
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
    final group =
        engine.read('settings', 'general')!['currentGroupId'] as String;
    final student =
        engine.saveRecord('students', null, {
              'name': 'سارة',
              'code': 'S1',
              'enrollmentDate': '2026-11-01',
            })['id']
            as String;
    engine.prepareCohort();
    for (var day = 1; day <= 4; day++) {
      final date = '2026-11-0$day';
      final session =
          engine.saveRecord('sessions', null, {
                'title': 'حصة $day',
                'academicYearId': year,
                'groupId': group,
                'date': date,
                'startTime': '10:00',
                'endTime': '11:00',
              })['id']
              as String;
      engine.dispatch('saveAcademicRecords', {
        'mode': 'attendance',
        'sourceCollection': 'sessions',
        'sourceId': session,
        'rows': [
          {'studentId': student, 'status': day == 1 ? 'present' : 'absent'},
        ],
      });
    }
    final board = engine.query('teacherBoard', {'month': '2026-11'});
    final row = (board['students'] as List).cast<Map>().single;
    expect(row['payment'], 'نص شهر');
  });
  test('home today cards stay zero when roster is empty', () {
    final e = SchoolEngine()..prepareCohort();
    final settings = e.read('settings', 'general')!;
    final year = settings['currentYearId'] as String;
    final group = settings['currentGroupId'] as String;
    final today = cairoToday();
    final student =
        e.saveRecord('students', null, {
              'name': 'قديم',
              'code': 'OLD',
              'enrollmentDate': today,
            })['id']
            as String;
    e.prepareCohort();
    final session =
        e.saveRecord('sessions', null, {
              'title': 'حصة',
              'academicYearId': year,
              'groupId': group,
              'date': today,
              'startTime': '09:00',
              'endTime': '10:00',
            })['id']
            as String;
    e.dispatch('saveAcademicRecords', {
      'mode': 'attendance',
      'sourceCollection': 'sessions',
      'sourceId': session,
      'rows': [
        {'studentId': student, 'status': 'present'},
      ],
    });
    expect(e.query('teacherBoard', {})['todayPresent'], 1);
    e.saveRecord('students', student, {
      ...e.read('students', student)!,
      'status': 'archived',
    });
    final board = e.query('teacherBoard', {});
    expect(board['activeStudents'], 0);
    expect(board['todayPresent'], 0);
    expect(board['todayAbsent'], 0);
    expect(board['todayUnrecorded'], 0);
  });

  test(
    'daily cards reflect only current members and their latest valid session',
    () {
      final e = SchoolEngine()..prepareCohort();
      final settings = e.read('settings', 'general')!;
      final year = settings['currentYearId'];
      final group = settings['currentGroupId'];
      final today = cairoToday();
      final student = e.saveRecord('students', null, {
        'name': 'طالب فعلي',
        'code': 'ACTUAL',
        'enrollmentDate': today,
      })['id'];
      e.prepareCohort();
      String session(String time) =>
          e.saveRecord('sessions', null, {
                'title': time,
                'academicYearId': year,
                'groupId': group,
                'date': today,
                'startTime': time,
                'endTime': '23:00',
              })['id']
              as String;
      void record(String source, String status) =>
          e.dispatch('saveAcademicRecords', {
            'mode': 'attendance',
            'sourceCollection': 'sessions',
            'sourceId': source,
            'rows': [
              {
                ...?e
                    .list('attendanceRecords')
                    .rows
                    .where(
                      (r) =>
                          r['sourceId'] == source && r['studentId'] == student,
                    )
                    .firstOrNull,
                'studentId': student,
                'status': status,
              },
            ],
          });
      Map<String, dynamic> board() => e.query('teacherBoard', {});
      expect(board()['todayUnrecorded'], 1);
      final first = session('09:00');
      record(first, 'present');
      final second = session('11:00');
      record(second, 'late');
      expect(board()['todayPresent'], 1); // Not two attendance rows.
      record(second, 'absent');
      expect(board()['todayPresent'], 0);
      expect(board()['todayAbsent'], 1);
      e.saveRecord('sessions', second, {
        ...e.read('sessions', second)!,
        'status': 'archived',
      });
      expect(board()['todayPresent'], 1);
      expect(board()['todayAbsent'], 0);
      e.saveRecord('students', student as String, {
        ...e.read('students', student)!,
        'status': 'archived',
      });
      expect(board()['activeStudents'], 0);
      expect(board()['todayPresent'], 0);
      expect(board()['todayAbsent'], 0);
      expect(board()['todayUnrecorded'], 0);
      // The original attendance remains available in history.
      expect(e.list('attendanceRecords').rows.length, 2);
      e.saveRecord('students', student, {
        ...e.read('students', student)!,
        'status': 'active',
      });
      expect(board()['todayPresent'], 1);
      final backup = e.exportBackup();
      final data = backup['data'] as Map;
      final attendance = data['attendanceRecords'] as List;
      attendance.add({
        ...Map<String, dynamic>.from(attendance.first as Map),
        'id': 'orphan',
        'studentId': 'missing',
      });
      attendance.add({
        ...Map<String, dynamic>.from(attendance.first as Map),
        'id': 'other_group',
        'groupId': 'elsewhere',
      });
      attendance.add({
        ...Map<String, dynamic>.from(attendance.first as Map),
        'id': 'other_year',
        'academicYearId': 'old',
      });
      e.loadState(backup);
      expect(board()['todayPresent'], 1);
      expect(board()['todayAbsent'], 0);
      final report = e.report(
        year as String,
        today,
        today,
        group: group as String,
      );
      expect(report['todayPresent'], 1);
    },
  );
}
