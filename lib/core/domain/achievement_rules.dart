class AchievementRules {
  static List<Map<String, dynamic>> validate(dynamic value) {
    if (value is! List || value.length > 30) {
      throw StateError('عدد شروط الشارات غير صالح');
    }
    final seen = <String>{};
    return value.map((raw) {
      if (raw is! Map) {
        throw StateError('شرط غير صالح');
      }
      final r = Map<String, dynamic>.from(raw);
      if (r['badgeId'] is! String ||
          !RegExp(r'^[a-zA-Z0-9_-]{1,150}$').hasMatch(r['badgeId'] as String) ||
          !seen.add(r['badgeId'] as String) ||
          ![
            'attendance',
            'examAverage',
            'homework',
            'balance',
          ].contains(r['metric']) ||
          r['enabled'] is! bool ||
          r['threshold'] is! num ||
          !(r['threshold'] as num).isFinite ||
          r['threshold'] < 0 ||
          r['threshold'] > (r['metric'] == 'balance' ? 1000000 : 100) ||
          r['minimumRecords'] is! num ||
          r['minimumRecords'] < 1 ||
          r['minimumRecords'] > 1000 ||
          (r['minimumRecords'] as num).toInt() != r['minimumRecords']) {
        throw StateError('شرط شارة غير صالح أو مكرر');
      }
      return {
        'badgeId': r['badgeId'],
        'metric': r['metric'],
        'enabled': r['enabled'],
        'threshold': r['threshold'],
        'minimumRecords': r['minimumRecords'],
      };
    }).toList();
  }

  static bool eligible(Map rule, Map student) {
    final count = {
      'attendance': 'attendanceCount',
      'examAverage': 'examCount',
      'homework': 'homeworkCount',
    }[rule['metric']];
    return rule['enabled'] == true &&
        student[rule['metric']] != null &&
        student[rule['metric']] >= rule['threshold'] &&
        (count == null || student[count] >= rule['minimumRecords']);
  }
}
