import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/domain/catalog.dart';
import '../../students/data/student_report.dart';
import '../../../core/domain/record.dart';

class ExportService {
  String safeCell(dynamic v) {
    final s = v?.toString() ?? '';
    return RegExp(r'^[=+@\-\t\r]').hasMatch(s) ? "'$s" : s;
  }

  Future<void> download(String name, String content, String mime) async {
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode(content)),
      mimeType: mime,
      name: name,
    );
    await file.saveTo(name);
  }

  Future<void> csvRecords(ModuleSpec module, List<SchoolRecord> records) async {
    final rows = [
      module.fields.map((f) => f.label).toList(),
      ...records.map(
        (r) => module.fields.map((f) => safeCell(r.data[f.key])).toList(),
      ),
    ];
    await download(
      'genuis-${module.collection}.csv',
      '\uFEFF${csv.encode(rows)}',
      'text/csv;charset=utf-8',
    );
  }

  Future<List<Map<String, dynamic>>?> importStudents() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'CSV', extensions: ['csv']),
      ],
    );
    if (file == null) return null;
    if (await file.length() > 1024 * 1024) {
      throw StateError('الحد الأقصى للملف ١ ميجابايت.');
    }
    final rows = csv.decode(
      (await file.readAsString()).replaceFirst('\uFEFF', ''),
    );
    final fields = moduleFor('students').fields;
    if (rows.isEmpty ||
        rows.first.length != fields.length ||
        !List.generate(
          fields.length,
          (i) => rows.first[i].toString() == fields[i].label,
        ).every((v) => v)) {
      throw StateError('استخدم عناوين ملف تصدير الطلاب نفسه كقالب للاستيراد.');
    }
    if (rows.length > 101) throw StateError('الحد الأقصى للدفعة ١٠٠ طالب.');
    return rows
        .skip(1)
        .where((r) => r.any((v) => v.toString().trim().isNotEmpty))
        .map((row) {
          if (row.length != fields.length) {
            throw StateError('عدد أعمدة غير صحيح.');
          }
          return {
            for (var i = 0; i < fields.length; i++)
              fields[i].key: row[i].toString(),
          };
        })
        .toList();
  }

  Future<void> reportCsv(Map<String, dynamic> report) async {
    final students = (report['students'] as List).cast<Map>();
    final rows = <List<dynamic>>[
      ['جينيس • م. حسام عزت • مدرس البرمجة'],
      [
        'تقرير الأداء',
        report['yearName'] ?? report['year'],
        report['from'],
        report['to'],
        report['generatedAt'],
      ],
      if (report['filterDescription'] != null) [report['filterDescription']],
      [
        'الطالب',
        'الكود',
        'الحضور %',
        'متوسط الاختبارات %',
        'تسليم الواجب %',
        'المكتسب',
        'المخصوم',
        'الرصيد',
      ],
      ...students.map(
        (s) => [
          'name',
          'code',
          'attendance',
          'examAverage',
          'homework',
          'earned',
          'deducted',
          'balance',
        ].map((k) => safeCell(s[k])).toList(),
      ),
    ];
    await download(
      'genuis-report.csv',
      '\uFEFF${csv.encode(rows)}',
      'text/csv;charset=utf-8',
    );
  }

  Future<Uint8List> buildReportPdf(Map<String, dynamic> report) async {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo.ttf'));
    final document = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );
    final students = (report['students'] as List).cast<Map>();
    document.addPage(
      pw.MultiPage(
        textDirection: pw.TextDirection.rtl,
        build: (_) => [
          pw.Text('جينيس', style: pw.TextStyle(fontSize: 24)),
          pw.Text('م. حسام عزت • مدرس البرمجة'),
          pw.Text(
            'تقرير الأداء الدراسي • العام ${report['yearName'] ?? report['year']}',
          ),
          pw.Text('من ${report['from']} إلى ${report['to']}'),
          pw.Text('تاريخ الإصدار: ${report['generatedAt']}'),
          if (report['filterDescription'] != null)
            pw.Text(report['filterDescription']),
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headers: ['الرصيد', 'المتوسط %', 'الحضور %', 'الطالب'],
            data: students
                .map(
                  (s) => [
                    s['balance'],
                    s['examAverage'] ?? '—',
                    s['attendance'] ?? '—',
                    s['name'],
                  ],
                )
                .toList(),
            cellStyle: pw.TextStyle(font: font, fontSize: 9),
            headerStyle: pw.TextStyle(font: font, fontSize: 10),
            cellAlignment: pw.Alignment.centerRight,
          ),
        ],
      ),
    );
    return document.save();
  }

  Future<void> studentCsv(StudentReport report) async {
    final rows = <List<String>>[
      ['جينيس • م. حسام عزت • مدرس البرمجة'],
      [
        'تقرير الطالب',
        report.name,
        report.year,
        report.dateRange,
        report.generatedAt,
      ],
      for (final section in report.sections.entries) ...[
        [section.key],
        ['التاريخ', 'السجل', 'التفاصيل'],
        if (section.value.isEmpty) ['لا توجد سجلات'],
        ...section.value,
      ],
    ];
    await download(
      'genuis-student.csv',
      '\uFEFF${csv.encode(rows.map((row) => row.map(safeCell).toList()).toList())}',
      'text/csv;charset=utf-8',
    );
  }

  Future<Uint8List> buildStudentPdf(StudentReport report) async {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo.ttf'));
    final document = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );
    for (final section in report.sections.entries) {
      document.addPage(
        pw.MultiPage(
          maxPages: 500,
          textDirection: pw.TextDirection.rtl,
          build: (_) => [
            pw.Text('جينيس • تقرير الطالب', style: pw.TextStyle(fontSize: 20)),
            pw.Text('م. حسام عزت • مدرس البرمجة'),
            pw.Text(report.name),
            pw.Text('العام الدراسي: ${report.year}'),
            pw.Text('الفترة: ${report.dateRange}'),
            pw.Text('تاريخ الإصدار: ${report.generatedAt}'),
            pw.SizedBox(height: 16),
            pw.Text(section.key, style: pw.TextStyle(fontSize: 16)),
            if (section.value.isEmpty) pw.Text('لا توجد سجلات'),
            if (section.value.isNotEmpty)
              pw.TableHelper.fromTextArray(
                headers: ['التفاصيل', 'السجل', 'التاريخ'],
                data: section.value
                    .map((row) => row.reversed.toList())
                    .toList(),
                cellStyle: pw.TextStyle(font: font, fontSize: 9),
                headerStyle: pw.TextStyle(font: font, fontSize: 10),
                cellAlignment: pw.Alignment.centerRight,
              ),
          ],
        ),
      );
    }
    return document.save();
  }

  Future<void> studentPdf(StudentReport report) async {
    final bytes = await buildStudentPdf(report);
    await Printing.layoutPdf(
      onLayout: (_) => bytes,
      name: 'genuis-student.pdf',
    );
  }

  Future<void> reportPdf(Map<String, dynamic> report) async {
    final bytes = await buildReportPdf(report);
    await Printing.layoutPdf(onLayout: (_) => bytes, name: 'genuis-report.pdf');
  }
}
