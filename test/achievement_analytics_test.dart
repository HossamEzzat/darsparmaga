import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/core/domain/achievement_rules.dart';
import 'package:darsparmaga/core/domain/report_analytics.dart';

void main() {
  test('achievement needs enabled criterion and minimum evidence', () {
    final rule = AchievementRules.validate([
      {
        'badgeId': 'b',
        'metric': 'examAverage',
        'enabled': true,
        'threshold': 80,
        'minimumRecords': 2,
      },
    ]).single;
    expect(
      AchievementRules.eligible(rule, {'examAverage': 90, 'examCount': 1}),
      false,
    );
    expect(
      AchievementRules.eligible(rule, {'examAverage': 90, 'examCount': 2}),
      true,
    );
    expect(
      AchievementRules.eligible(
        {...rule, 'enabled': false},
        {'examAverage': 100, 'examCount': 20},
      ),
      false,
    );
    expect(() => AchievementRules.validate([rule, rule]), throwsStateError);
  });
  test(
    'historical rank uses dated ledger and includes students with zero points',
    () {
      final result = ReportAnalytics.build(
        [
          {'id': 'a', 'name': 'أحمد'},
          {'id': 'b', 'name': 'علي'},
        ],
        {
          'pointTransactions': [
            {
              'studentId': 'a',
              'amount': 10,
              'createdAt': '2026-09-01T12:00:00Z',
            },
            {
              'studentId': 'b',
              'amount': 20,
              'createdAt': '2026-10-10T12:00:00Z',
            },
            {
              'studentId': 'a',
              'amount': 100,
              'createdAt': '2026-11-01T12:00:00Z',
            },
          ],
          'attendanceRecords': [],
          'examResults': [],
          'homeworkSubmissions': [],
        },
        '2026-10-01',
        '2026-10-31',
        ['2026-10'],
        (d) => d.toIso8601String().substring(0, 10),
      );
      final rows = result['rankingChanges'] as List;
      expect(rows.first['studentId'], 'b');
      expect(rows.first['previousRank'], 2);
      expect(rows.first['change'], 1);
      expect((result['monthlyEngagement'] as List).single['netPoints'], 20);
    },
  );
}
