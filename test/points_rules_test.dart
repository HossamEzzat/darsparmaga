import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/core/domain/school_engine.dart';
import 'package:darsparmaga/core/domain/points_rules.dart';

void main() {
  test('rules disabled by default and grade threshold is required', () {
    expect(
      PointsRules.amount([], 'exam', {
        'status': 'present',
        'score': 100,
        'maxScore': 100,
      }),
      0,
    );
    final rules = PointsRules.validate([
      {
        'mode': 'exam',
        'status': 'present',
        'enabled': true,
        'amount': 15,
        'minimumPercentage': 90,
      },
    ]);
    expect(
      PointsRules.amount(rules, 'exam', {
        'status': 'present',
        'score': 89,
        'maxScore': 100,
      }),
      0,
    );
    expect(
      PointsRules.amount(rules, 'exam', {
        'status': 'present',
        'score': 90,
        'maxScore': 100,
      }),
      15,
    );
    expect(() => PointsRules.validate([...rules, ...rules]), throwsStateError);
  });
  test('local automatic ledger corrects without rewriting transactions or rule snapshot', () {
    final e = SchoolEngine();
    String save(String c, Map<String, dynamic> d) =>
        e.saveRecord(c, null, d)['id'] as String;
    final y = save('academicYears', {
      'name': 'عام',
      'startDate': '2026-01-01',
      'endDate': '2026-12-31',
    });
    final g = save('groups', {
      'name': 'مجموعة',
      'academicYearId': y,
      'schedule': 'السبت',
    });
    final s = save('students', {
      'name': 'طالب',
      'code': 's',
      'enrollmentDate': '2026-01-01',
    });
    save('enrollments', {'studentId': s, 'academicYearId': y, 'groupId': g});
    final session = save('sessions', {
      'title': 'حصة',
      'academicYearId': y,
      'groupId': g,
      'date': '2026-11-12',
      'startTime': '09:00',
      'endTime': '10:00',
    });
    void rule(int amount) => e.dispatch('savePointsRules', {
      'pointsRules': [
        {
          'mode': 'attendance',
          'status': 'present',
          'enabled': true,
          'amount': amount,
          'minimumPercentage': 0,
        },
      ],
    });
    rule(10);
    void record(String status) {
      final previous = e.list('attendanceRecords').rows;
      e.dispatch('saveAcademicRecords', {
        'mode': 'attendance',
        'sourceCollection': 'sessions',
        'sourceId': session,
        'rows': [
          {
            'studentId': s,
            'status': status,
            if (previous.isNotEmpty) 'updatedAt': previous.first['updatedAt'],
          },
        ],
      });
    }

    record('present');
    rule(99);
    record('absent');
    record('present');
    expect(e.list('pointBalances').rows.single['balance'], 10);
    expect(
      e.list('pointTransactions').rows.map((r) => r['amount']).toList()..sort(),
      [-10, 10, 10],
    );
    record('present');
    expect(e.list('pointTransactions').rows.length, 3);
  });
}
