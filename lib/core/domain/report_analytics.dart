class ReportAnalytics {
  static Map<String, dynamic> build(
    List<Map<String, dynamic>> students,
    Map<String, List<Map<String, dynamic>>> data,
    String from,
    String to,
    List<String> months,
    String Function(DateTime) cairoDate,
  ) {
    String date(Map r) =>
        r['date'] as String? ??
        cairoDate(DateTime.parse(r['createdAt'] as String));
    List<Map<String, dynamic>> rankAt(String end, bool inclusive) {
      final rows = students
          .map(
            (s) => {
              'studentId': s['id'],
              'balance': data['pointTransactions']!
                  .where(
                    (r) =>
                        r['studentId'] == s['id'] &&
                        (inclusive
                            ? date(r).compareTo(end) <= 0
                            : date(r).compareTo(end) < 0),
                  )
                  .fold<num>(0, (n, r) => n + (r['amount'] as num)),
            },
          )
          .toList();
      rows.sort((a, b) {
        final comparison = (b['balance'] as num).compareTo(a['balance'] as num);
        return comparison != 0
            ? comparison
            : '${a['studentId']}'.compareTo('${b['studentId']}');
      });
      return rows;
    }

    final before = rankAt(from, false), after = rankAt(to, true);
    return {
      'rankingChanges': after
          .asMap()
          .entries
          .map(
            (e) => {
              ...e.value,
              'name': students.firstWhere(
                (s) => s['id'] == e.value['studentId'],
              )['name'],
              'rank': e.key + 1,
              'previousRank':
                  before.indexWhere(
                    (s) => s['studentId'] == e.value['studentId'],
                  ) +
                  1,
              'change':
                  before.indexWhere(
                    (s) => s['studentId'] == e.value['studentId'],
                  ) -
                  e.key,
            },
          )
          .toList(),
      'performance': students.map((s) {
        final grades =
            data['examResults']!
                .where(
                  (r) =>
                      r['studentId'] == s['id'] &&
                      r['score'] != null &&
                      date(r).compareTo(from) >= 0 &&
                      date(r).compareTo(to) <= 0,
                )
                .toList()
              ..sort((a, b) {
                final c = date(a).compareTo(date(b));
                return c != 0 ? c : '${a['id']}'.compareTo('${b['id']}');
              });
        num percentage(Map r) =>
            (r['score'] as num) / (r['maxScore'] as num) * 100;
        return {
          'studentId': s['id'],
          'name': s['name'],
          'examChange': grades.length < 2
              ? null
              : percentage(grades.last) - percentage(grades[grades.length - 2]),
        };
      }).toList(),
      'monthlyEngagement': months.map((month) {
        List<Map<String, dynamic>> rows(String c) => data[c]!
            .where(
              (r) =>
                  date(r).startsWith(month) &&
                  date(r).compareTo(from) >= 0 &&
                  date(r).compareTo(to) <= 0,
            )
            .toList();
        final grades = rows('examResults')
            .where((r) => r['score'] != null)
            .toList();
        return {
          'name': month,
          'present': rows('attendanceRecords')
              .where((r) => ['present', 'late'].contains(r['status']))
              .length,
          'submitted': rows('homeworkSubmissions')
              .where((r) => ['submitted', 'late'].contains(r['status']))
              .length,
          'examAverage': grades.isEmpty
              ? null
              : grades.fold<num>(
                      0,
                      (n, r) =>
                          n +
                          (r['score'] as num) / (r['maxScore'] as num) * 100,
                    ) /
                    grades.length,
          'netPoints': rows('pointTransactions')
              .fold<num>(0, (n, r) => n + (r['amount'] as num)),
        };
      }).toList(),
    };
  }
}
