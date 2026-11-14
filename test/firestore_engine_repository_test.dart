import 'dart:convert';

import 'package:darsparmaga/core/domain/school_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('engine backup round-trip keeps student and balance rows', () {
    final engine = SchoolEngine();
    engine.saveRecord('academicYears', 'y1', {
      'name': '2026',
      'startDate': '2026-09-01',
      'endDate': '2027-06-30',
    });
    engine.dispatch('activateYear', {'id': 'y1'});
    engine.saveRecord('students', 's1', {
      'name': 'طالب',
      'code': 'A1',
      'enrollmentDate': '2026-09-01',
    });
    engine.dispatch('adjustPoints', {
      'studentId': 's1',
      'academicYearId': 'y1',
      'amount': 5,
      'reason': 'مكافأة',
      'requestId': 'r1',
    });

    final backup = engine.exportBackup();
    final clone = SchoolEngine()..loadState(backup);
    expect(clone.read('students', 's1')?['name'], 'طالب');
    final balances = ((backup['data'] as Map)['pointBalances'] as List)
        .cast<Map>();
    expect(balances.single['balance'], 5);
    expect(
      clone.read('pointBalances', balances.single['id'] as String)?['balance'],
      5,
    );

    final encoded = jsonEncode(backup);
    final again = SchoolEngine()
      ..loadState(Map<String, dynamic>.from(jsonDecode(encoded) as Map));
    expect(
      again.read('pointBalances', balances.single['id'] as String)?['balance'],
      5,
    );
  });
}
