import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:darsparmaga/core/data/preview_repository.dart';

void main() {
  test('terms belong to a year and constrain session dates', () async {
    final repo = PreviewRepository();
    final year = await create(repo, 'academicYears', {
      'name': 'عام',
      'startDate': '2026-01-01',
      'endDate': '2026-12-31',
    });
    await expectLater(
      repo.save('terms', null, {
        'name': 'خارج النطاق',
        'academicYearId': year,
        'startDate': '2025-09-01',
        'endDate': '2026-01-20',
      }),
      throwsStateError,
    );
    final term = await create(repo, 'terms', {
      'name': 'الأول',
      'academicYearId': year,
      'startDate': '2026-01-01',
      'endDate': '2026-06-30',
    });
    final group = await create(repo, 'groups', {
      'name': 'مجموعة',
      'academicYearId': year,
      'schedule': 'السبت',
    });
    final data = {
      'title': 'درس',
      'academicYearId': year,
      'groupId': group,
      'termId': term,
      'date': '2026-07-01',
      'startTime': '09:00',
      'endTime': '10:00',
    };
    await expectLater(repo.save('sessions', null, data), throwsStateError);
    await repo.save('sessions', null, {...data, 'date': '2026-06-01'});
    expect((await repo.list('sessions')).records.single.text('termId'), term);
    final saved = await repo.get('terms', term);
    await expectLater(
      repo.save('terms', term, {...saved!.data, 'endDate': '2026-05-31'}),
      throwsStateError,
    );
  });

  test('a failed local restore rolls back the entire operation', () async {
    final repo = PreviewRepository();
    await expectLater(
      repo.restore({
        'version': 1,
        'data': {
          'students': [
            {'id': 'valid', 'name': 'test'},
            {'id': 'invalid/id'},
          ],
        },
      }),
      throwsA(isA<StateError>()),
    );
    expect((await repo.list('students')).records, isEmpty);
  });

  test('local school records attendance, points, and reports', () async {
    final repo = PreviewRepository();
    final year = await create(repo, 'academicYears', {
      'name': 'عام اختبار',
      'startDate': '2026-01-01',
      'endDate': '2026-12-31',
    });
    final group = await create(repo, 'groups', {
      'name': 'مجموعة اختبار',
      'academicYearId': year,
      'schedule': 'السبت',
    });
    final student = await create(repo, 'students', {
      'name': 'طالب اختبار',
      'code': 'TEST1',
      'enrollmentDate': '2026-11-07',
    });
    await expectLater(
      repo.save('students', null, {
        'name': 'مكرر',
        'code': 'TEST1',
        'enrollmentDate': '2026-11-07',
      }),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'كود الطالب مستخدم بالفعل',
        ),
      ),
    );
    await repo.save('enrollments', null, {
      'studentId': student,
      'academicYearId': year,
      'groupId': group,
    });
    final session = await create(repo, 'sessions', {
      'title': 'الدرس',
      'academicYearId': year,
      'groupId': group,
      'date': '2026-11-07',
      'startTime': '10:00',
      'endTime': '11:00',
    });
    await repo.command('saveAcademicRecords', {
      'mode': 'attendance',
      'sourceCollection': 'sessions',
      'sourceId': session,
      'rows': [
        {'studentId': student, 'status': 'present'},
      ],
    });
    final attendance = await repo.list(
      'attendanceRecords',
      year: year,
      group: group,
    );
    expect(attendance.records, hasLength(1));
    await repo.command('saveAcademicRecords', {
      'mode': 'attendance',
      'sourceCollection': 'sessions',
      'sourceId': session,
      'rows': [
        {
          'studentId': student,
          'status': 'late',
          'updatedAt': attendance.records.single.data['updatedAt'],
        },
      ],
    });
    expect(
      (await repo.list('attendanceRecords', year: year, group: group)).records,
      hasLength(1),
    );
    final exam = await create(repo, 'exams', {
      'title': 'اختبار',
      'academicYearId': year,
      'groupId': group,
      'date': '2026-11-07',
      'maxScore': 20,
    });
    await expectLater(
      repo.command('saveAcademicRecords', {
        'mode': 'exam',
        'sourceCollection': 'exams',
        'sourceId': exam,
        'rows': [
          {'studentId': student, 'status': 'present', 'score': 21},
        ],
      }),
      throwsA(isA<StateError>()),
    );
    await repo.command('saveAcademicRecords', {
      'mode': 'exam',
      'sourceCollection': 'exams',
      'sourceId': exam,
      'rows': [
        {'studentId': student, 'status': 'present', 'score': 18},
      ],
    });
    final homework = await create(repo, 'homework', {
      'title': 'واجب',
      'academicYearId': year,
      'groupId': group,
      'dueDate': '2026-11-07',
      'maxScore': 10,
    });
    await repo.command('saveAcademicRecords', {
      'mode': 'homework',
      'sourceCollection': 'homework',
      'sourceId': homework,
      'rows': [
        {'studentId': student, 'status': 'submitted', 'score': 8},
      ],
    });
    final pointData = {
      'studentId': student,
      'academicYearId': year,
      'amount': 100,
      'reason': 'مشاركة',
      'requestId': 'same-request',
    };
    await repo.command('adjustPoints', pointData);
    await repo.command('adjustPoints', pointData);
    expect(
      (await repo.list(
        'pointTransactions',
        year: year,
        student: student,
      )).records,
      hasLength(1),
    );
    await expectLater(
      repo.command('adjustPoints', {...pointData, 'amount': 101}),
      throwsA(isA<StateError>()),
    );
    final reward = await create(repo, 'rewards', {
      'name': 'مكافأة',
      'cost': 60,
    });
    await repo.command('redeemReward', {
      'studentId': student,
      'academicYearId': year,
      'rewardId': reward,
      'requestId': 'reward1',
    });
    await expectLater(
      repo.command('redeemReward', {
        'studentId': student,
        'academicYearId': year,
        'rewardId': reward,
        'requestId': 'reward2',
      }),
      throwsA(isA<StateError>()),
    );
    await repo.command('adjustPoints', {
      ...pointData,
      'amount': 10,
      'requestId': 'correction',
    });
    final correction = (await repo.list(
      'pointTransactions',
      year: year,
      student: student,
    )).records.where((row) => row.number('amount') == 10).single;
    await repo.command('reversePoints', {
      'studentId': student,
      'academicYearId': year,
      'transactionId': correction.id,
      'reason': 'تصحيح',
      'requestId': 'reverse1',
    });
    await expectLater(
      repo.command('reversePoints', {
        'studentId': student,
        'academicYearId': year,
        'transactionId': correction.id,
        'reason': 'تصحيح',
        'requestId': 'reverse2',
      }),
      throwsA(isA<StateError>()),
    );
    final report = await repo.report(year, '2026-01-01', '2026-12-31');
    expect(report['totalStudents'], 1);
    expect(report['students'][0]['examAverage'], 90);
    expect(report['students'][0]['balance'], 40);
    expect(report['attendance'], 100);
    await expectLater(
      repo.restore(await repo.backup()),
      throwsA(isA<StateError>()),
    );
    final found = await repo.query('searchRecords', {'query': 'طالب'});
    expect(found['results'][0]['id'], student);
    final day = await repo.query('calendarSessions', {
      'year': year,
      'date': '2026-11-07',
    });
    expect(day['rows'][0]['title'], 'الدرس');
    await repo.command('activateYear', {'id': year});
    await create(repo, 'sessions', {
      'title': 'درس قادم',
      'academicYearId': year,
      'groupId': group,
      'date': '2099-01-01',
      'startTime': '10:00',
      'endTime': '11:00',
    });
    await repo.command('refreshNotifications', {});
    expect((await repo.list('notifications')).records, isNotEmpty);
  });

  test('local records survive reloading the device store', () async {
    SharedPreferences.setMockInitialValues({});
    final first = PreviewRepository();
    await first.load();
    await first.save('students', null, {
      'name': 'أحمد',
      'code': 'AH1',
      'enrollmentDate': '2026-11-07',
    });
    final second = PreviewRepository();
    await second.load();
    expect((await second.list('students')).records.single.title, 'أحمد');
  });
}

Future<String> create(
  PreviewRepository repo,
  String collection,
  Map<String, dynamic> data,
) async {
  await repo.save(collection, null, data);
  final page = await repo.list(collection);
  return page.records.last.id;
}
