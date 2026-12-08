import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/core/domain/school_engine.dart';

void main() {
  test('evaluation grades mix attendance homework form and exams', () {
    final engine = SchoolEngine()..prepareCohort();
    final year = engine.read('settings', 'general')!['currentYearId'] as String;
    final group =
        engine.read('settings', 'general')!['currentGroupId'] as String;
    final student =
        engine.saveRecord('students', null, {
              'name': 'مريم',
              'code': 'M1',
              'enrollmentDate': '2026-11-01',
            })['id']
            as String;
    engine.prepareCohort();
    for (var day = 1; day <= 2; day++) {
      final session =
          engine.saveRecord('sessions', null, {
                'title': 'حصة $day',
                'academicYearId': year,
                'groupId': group,
                'date': '2026-11-0$day',
                'startTime': '10:00',
                'endTime': '11:00',
              })['id']
              as String;
      engine.dispatch('saveAcademicRecords', {
        'mode': 'attendance',
        'sourceCollection': 'sessions',
        'sourceId': session,
        'rows': [
          {'studentId': student, 'status': day == 1 ? 'present' : 'late'},
        ],
      });
    }
    final homework =
        engine.saveRecord('homework', null, {
              'title': 'واجب ١',
              'academicYearId': year,
              'groupId': group,
              'dueDate': '2026-11-05',
              'maxScore': 10,
            })['id']
            as String;
    engine.dispatch('saveAcademicRecords', {
      'mode': 'homework',
      'sourceCollection': 'homework',
      'sourceId': homework,
      'rows': [
        {
          'studentId': student,
          'status': 'submitted',
          'score': 8,
          'formScore': 9,
        },
      ],
    });
    final exam =
        engine.saveRecord('exams', null, {
              'title': 'كويز',
              'academicYearId': year,
              'groupId': group,
              'date': '2026-11-06',
              'maxScore': 20,
            })['id']
            as String;
    engine.dispatch('saveAcademicRecords', {
      'mode': 'exam',
      'sourceCollection': 'exams',
      'sourceId': exam,
      'rows': [
        {'studentId': student, 'status': 'present', 'score': 16},
      ],
    });
    final board = engine.query('teacherBoard', {'month': '2026-11'});
    final row = (board['students'] as List).cast<Map>().single;
    expect(row['attendanceGrade'], closeTo(85, 0.01));
    expect(row['homeworkGrade'], closeTo(80, 0.01));
    expect(row['formGrade'], closeTo(90, 0.01));
    expect(row['examAverage'], closeTo(80, 0.01));
    expect(row['evaluationGrade'], closeTo(83.75, 0.01));
    expect(board['rankingRule'], rankingScoreRule);
  });

  test(
    'payment follows attended session counts: 5-6 half, more than 6 full',
    () {
      final engine = SchoolEngine()..prepareCohort();
      final year =
          engine.read('settings', 'general')!['currentYearId'] as String;
      final group =
          engine.read('settings', 'general')!['currentGroupId'] as String;
      String student(String name, String code) {
        final id =
            engine.saveRecord('students', null, {
                  'name': name,
                  'code': code,
                  'enrollmentDate': '2026-11-01',
                })['id']
                as String;
        engine.prepareCohort();
        return id;
      }

      final full = student('أحمد', 'A1');
      final half = student('سارة', 'S1');
      final low = student('ليلى', 'L1');
      for (var day = 1; day <= 7; day++) {
        final session =
            engine.saveRecord('sessions', null, {
                  'title': 'حصة $day',
                  'academicYearId': year,
                  'groupId': group,
                  'date': '2026-11-${day.toString().padLeft(2, '0')}',
                  'startTime': '10:00',
                  'endTime': '11:00',
                })['id']
                as String;
        engine.dispatch('saveAcademicRecords', {
          'mode': 'attendance',
          'sourceCollection': 'sessions',
          'sourceId': session,
          'rows': [
            {'studentId': full, 'status': 'present'},
            {'studentId': half, 'status': day <= 5 ? 'present' : 'absent'},
            {'studentId': low, 'status': day == 1 ? 'late' : 'absent'},
          ],
        });
      }
      final board = engine.query('teacherBoard', {'month': '2026-11'});
      final rows = {
        for (final row in (board['students'] as List).cast<Map>())
          row['name']: row,
      };
      expect(rows['أحمد']!['payment'], 'شهر كامل');
      expect(rows['سارة']!['payment'], 'نص شهر');
      expect(rows['ليلى']!['payment'], 'أقل من النص');
      expect(rows['ليلى']!['present'], 1);
      expect(board['fullMonthCount'], 1);
      expect(board['halfMonthCount'], 1);
      expect(board['belowHalfCount'], 1);
      expect(board['activeStudents'], 3);
      expect(board['joinedThisMonth'], 3);
    },
  );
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

  test('session log keeps every class and monthly census freezes once', () {
    expect(attendanceTier(4, 8), 'أقل من النص');
    expect(attendanceTier(5, 8), 'نص شهر');
    expect(attendanceTier(6, 8), 'نص شهر');
    expect(attendanceTier(7, 8), 'شهر كامل');

    final engine = SchoolEngine()..prepareCohort();
    final settings = engine.read('settings', 'general')!;
    final year = settings['currentYearId'];
    final group = settings['currentGroupId'];
    final first =
        engine.saveRecord('students', null, {
              'name': 'نورة',
              'code': 'N1',
              'enrollmentDate': '2026-10-20',
            })['id']
            as String;
    engine.prepareCohort();
    final session =
        engine.saveRecord('sessions', null, {
              'title': 'حصة نوفمبر',
              'academicYearId': year,
              'groupId': group,
              'date': '2026-11-03',
              'startTime': '09:00',
              'endTime': '10:00',
            })['id']
            as String;
    engine.dispatch('saveAcademicRecords', {
      'mode': 'attendance',
      'sourceCollection': 'sessions',
      'sourceId': session,
      'rows': [
        {'studentId': first, 'status': 'present'},
      ],
    });
    final november = engine.dispatch('captureMonthReport', {
      'date': '2026-11-01',
    });
    expect(november['created'], true);
    expect(november['activeStudents'], 1);
    expect(november['trend'], 'أول رصد');
    expect(november['onFirstDay'], true);
    expect(november['capturedOn'], '2026-11-01');
    expect(november['recordedOn'], '2026-11-01');
    expect(november['lateRecorded'], false);

    engine.saveRecord('students', null, {
      'name': 'يوسف',
      'code': 'Y1',
      'enrollmentDate': '2026-11-20',
    });
    engine.prepareCohort();
    final repeat = engine.dispatch('captureMonthReport', {
      'date': '2026-11-20',
    });
    expect(repeat['created'], false);
    expect(repeat['activeStudents'], 1);

    // Opening after day 1 still freezes a day-1 census for the new month.
    final december = engine.dispatch('captureMonthReport', {
      'date': '2026-12-08',
    });
    expect(december['created'], true);
    expect(december['capturedOn'], '2026-12-01');
    expect(december['recordedOn'], '2026-12-08');
    expect(december['lateRecorded'], true);
    expect(december['onFirstDay'], true);
    // Yosef joined mid-November, so he counts on December 1.
    expect(december['activeStudents'], 2);
    expect(december['trend'], 'زيادة');
    expect(december['delta'], 1);
    expect((december['topThree'] as List).single['name'], 'نورة');
    expect(december['rankingRule'], rankingScoreRule);

    engine.saveRecord('students', null, {
      'name': 'بعد الرصد',
      'code': 'Z1',
      'enrollmentDate': '2026-12-03',
    });
    engine.prepareCohort();
    final frozen = engine.dispatch('captureMonthReport', {
      'date': '2026-12-10',
    });
    expect(frozen['created'], false);
    expect(frozen['activeStudents'], 2);
    expect(engine.query('teacherBoard', {})['activeStudents'], 3);
    expect(engine.query('teacherBoard', {})['rankingRule'], rankingScoreRule);

    final log = engine.query('sessionLog', {});
    final row = (log['rows'] as List).cast<Map>().single;
    expect(row['title'], 'حصة نوفمبر');
    expect(row['present'], 1);
    expect(row['students'], 3);
    expect(row['unrecorded'], 2);
  });

  test('legacy data is deleted once and new students stay', () {
    final seeded = SchoolEngine()..prepareCohort();
    seeded.saveRecord('students', null, {
      'name': 'قديم',
      'code': 'OLD',
      'enrollmentDate': '2026-10-01',
    });
    final backup = seeded.exportBackup();
    final settings = ((backup['data'] as Map)['settings'] as List).cast<Map>();
    settings
        .firstWhere((row) => row['id'] == 'general')
        .remove('purgedGeneration');
    final legacy = SchoolEngine()..loadState(backup);
    expect(legacy.list('students').rows, isNotEmpty);
    expect(legacy.dispatch('purgeLegacyCohort', {})['purged'], true);
    expect(legacy.list('students').rows, isEmpty);
    legacy.prepareCohort();
    legacy.saveRecord('students', null, {
      'name': 'جديد',
      'code': 'NEW',
      'enrollmentDate': '2026-12-08',
    });
    expect(legacy.dispatch('purgeLegacyCohort', {})['purged'], false);
    expect(legacy.list('students').rows.single['name'], 'جديد');
  });
}
