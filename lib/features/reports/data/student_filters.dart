class StudentFilters {
  const StudentFilters({
    this.query = '',
    this.status = 'all',
    this.attendanceStatus = 'all',
    this.minPoints,
    this.maxPoints,
    this.minExam,
    this.maxExam,
    this.sort = 'name',
  });
  final String query, status, attendanceStatus, sort;
  final num? minPoints, maxPoints, minExam, maxExam;
  List<Map<String, dynamic>> apply(List students) {
    for (final pair in [
      [minPoints, maxPoints],
      [minExam, maxExam],
    ]) {
      if (pair[0] != null && pair[1] != null && pair[0]! > pair[1]!) {
        throw StateError('بداية النطاق يجب ألا تتجاوز نهايته');
      }
    }
    final rows = students.map((s) => Map<String, dynamic>.from(s as Map)).where(
      (s) {
        if (!'${s['name']} ${s['code']}'.contains(query.trim())) return false;
        if (status != 'all' && s['status'] != status) return false;
        if (attendanceStatus != 'all' &&
            ((s[attendanceStatus] as num?) ?? 0) == 0) {
          return false;
        }
        final points = s['balance'] as num;
        if (minPoints != null && points < minPoints! ||
            maxPoints != null && points > maxPoints!) {
          return false;
        }
        final exam = s['examAverage'] as num?;
        if ((minExam != null || maxExam != null) && exam == null) return false;
        if (minExam != null && exam! < minExam! ||
            maxExam != null && exam! > maxExam!) {
          return false;
        }
        return true;
      },
    ).toList();
    rows.sort((a, b) {
      final comparison = sort == 'name'
          ? '${a['name']}'.compareTo('${b['name']}')
          : ((b[sort] as num?) ?? -1).compareTo((a[sort] as num?) ?? -1);
      return comparison != 0
          ? comparison
          : '${a['studentId']}'.compareTo('${b['studentId']}');
    });
    return rows;
  }
}
