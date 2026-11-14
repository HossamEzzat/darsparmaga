import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/core/domain/school_engine.dart';
import 'package:darsparmaga/core/domain/validation.dart';
import 'package:darsparmaga/core/domain/record.dart';
import 'package:darsparmaga/features/reports/data/export_service.dart';

void main() {
  test('report months cross academic calendar year', () {
    expect(reportMonths('2026-11-01', '2027-02-01'), [
      '2026-11',
      '2026-12',
      '2027-01',
      '2027-02',
    ]);
  });
  test('Cairo calendar respects summer and winter time', () {
    expect(cairoToday(DateTime.utc(2026, 7, 1, 21, 30)), '2026-07-02');
    expect(cairoToday(DateTime.utc(2026, 1, 1, 21, 30)), '2026-01-01');
  });
  test('required Arabic names are validated', () {
    expect(validateField('  '), isNotNull);
    expect(validateField('أحمد'), isNull);
  });
  test('numeric inputs reject negative and non finite values', () {
    for (final value in ['-1', 'NaN', 'Infinity', 'abc']) {
      expect(validateField(value, kind: 'number'), isNotNull);
    }
    expect(validateField('20', kind: 'number'), isNull);
  });
  test('attendance excludes excused and includes late', () {
    expect(
      attendanceRate(['present', 'late', 'absent', 'excused']),
      closeTo(66.6667, .001),
    );
    expect(attendanceRate(['excused']), isNull);
    expect(attendanceRate([]), isNull);
  });
  test('grades cannot exceed maximum', () {
    expect(gradePercentage(15, 20), 75);
    expect(() => gradePercentage(21, 20), throwsArgumentError);
    expect(() => gradePercentage(0, 0), throwsArgumentError);
  });
  test('time is validated', () {
    expect(validateField('09:30', kind: 'time'), isNull);
    expect(validateField('25:80', kind: 'time'), isNotNull);
  });
  test('record round trip preserves Arabic and numbers', () {
    const record = SchoolRecord(
      id: '1',
      collection: 'students',
      data: {'name': 'أحمد', 'points': 30},
    );
    expect(SchoolRecord.fromJson(record.toJson()), record);
  });
  test('CSV export protects formula cells', () {
    final service = ExportService();
    for (final value in ['=1+1', '+cmd', '@sum', '-5']) {
      expect(service.safeCell(value).startsWith("'"), isTrue);
    }
    expect(service.safeCell('حسام'), 'حسام');
  });
}
