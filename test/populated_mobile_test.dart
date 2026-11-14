import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:darsparmaga/app/app.dart';
import 'package:darsparmaga/app/shell.dart';
import 'package:darsparmaga/core/data/preview_repository.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';
import 'package:darsparmaga/features/auth/data/firebase_auth_repository.dart';

void main() {
  for (final width in [360.0, 1440.0]) {
    testWidgets('populated dashboard reports and student profile at $width', (
      tester,
    ) async {
      final repo = PreviewRepository(), e = PreviewRepository().engine;
      String save(String c, Map<String, dynamic> data) =>
          e.saveRecord(c, null, data)['id'] as String;
      final year = save('academicYears', {
        'name': 'عام اختبار',
        'startDate': '2026-01-01',
        'endDate': '2026-12-31',
      });
      final group = save('groups', {
        'name': 'مجموعة اختبار',
        'academicYearId': year,
        'schedule': 'السبت',
      });
      final student = save('students', {
        'name': 'طالب اختبار ببيانات محلية',
        'code': 'TEST',
        'enrollmentDate': '2026-11-01',
      });
      save('enrollments', {
        'studentId': student,
        'academicYearId': year,
        'groupId': group,
      });
      e.dispatch('activateYear', {'id': year});
      e.dispatch('adjustPoints', {
        'studentId': student,
        'academicYearId': year,
        'amount': 20,
        'reason': 'اختبار',
        'requestId': 'widget-test',
      });
      repo.engine.loadState(e.exportBackup());
      GetIt.I.registerSingleton<SchoolRepository>(repo);
      GetIt.I.registerSingleton<AuthRepository>(PreviewAuthRepository());
      addTearDown(() => GetIt.I.reset());
      tester.view.physicalSize = Size(width, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const GenuisApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('استكشاف الواجهة'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('توزيع أرصدة الطلاب'),
        300,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 30,
      );
      expect(find.text('توزيع أرصدة الطلاب'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final router = GoRouter.of(tester.element(find.byType(AppShell)));
      router.go('/students/$student');
      await tester.pumpAndSettle();
      expect(find.text('طالب اختبار ببيانات محلية'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
