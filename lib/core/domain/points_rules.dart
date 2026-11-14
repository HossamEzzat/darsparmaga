class PointsRules {
  static List<Map<String, dynamic>> validate(dynamic value) {
    if (value is! List || value.length > 12) {
      throw StateError('عدد قواعد النقاط غير صالح');
    }
    final seen = <String>{};
    return value.map((raw) {
      if (raw is! Map) throw StateError('قاعدة غير صالحة');
      final r = Map<String, dynamic>.from(raw);
      final statuses = r['mode'] == 'homework'
          ? ['submitted', 'missing', 'late', 'excused']
          : ['present', 'absent', 'late', 'excused'];
      if (!['attendance', 'exam', 'homework'].contains(r['mode']) ||
          !statuses.contains(r['status']) ||
          r['enabled'] is! bool ||
          r['amount'] is! num ||
          (r['amount'] as num).toInt() != r['amount'] ||
          (r['amount'] as num).abs() > 10000 ||
          r['minimumPercentage'] is! num ||
          !(r['minimumPercentage'] as num).isFinite ||
          r['minimumPercentage'] < 0 ||
          r['minimumPercentage'] > 100 ||
          !seen.add('${r['mode']}:${r['status']}')) {
        throw StateError('قيمة قاعدة غير صالحة أو مكررة');
      }
      return {
        'mode': r['mode'],
        'status': r['status'],
        'enabled': r['enabled'],
        'amount': r['amount'],
        'minimumPercentage': r['minimumPercentage'],
      };
    }).toList();
  }

  static num amount(List rules, String mode, Map row) {
    for (final r in rules) {
      if (r['enabled'] != true ||
          r['mode'] != mode ||
          r['status'] != row['status']) {
        continue;
      }
      if (mode != 'attendance' &&
          r['minimumPercentage'] > 0 &&
          (row['score'] == null ||
              row['score'] / row['maxScore'] * 100 < r['minimumPercentage'])) {
        return 0;
      }
      return r['amount'] as num;
    }
    return 0;
  }
}
