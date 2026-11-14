import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/features/reports/data/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Arabic PDF generation supports a multi-page student report', () async {
    final data = {
      'year': '٢٠٢٦ / ٢٠٢٧',
      'from': '2026-09-01',
      'to': '2026-11-08',
      'generatedAt': '2026-11-08',
      'students': List.generate(
        100,
        (i) => {
          'name': 'طالب اختبار ${i + 1}',
          'balance': i,
          'examAverage': 75,
          'attendance': 90,
        },
      ),
    };
    final bytes = await ExportService().buildReportPdf(data);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(10000));
  });
}
