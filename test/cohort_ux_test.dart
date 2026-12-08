import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:darsparmaga/app/app.dart';
import 'package:darsparmaga/app/shell.dart';
import 'package:darsparmaga/core/data/preview_repository.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/features/auth/data/local_auth_repository.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';

void main() {
  late PreviewRepository repo;
  void setupRepository() {
    repo = PreviewRepository();
    GetIt.I.registerSingleton<SchoolRepository>(repo);
    GetIt.I.registerSingleton<AuthRepository>(LocalAuthRepository());
  }

  tearDown(() => GetIt.I.reset());
  test('empty prepared roster can restore but existing students are never replaced', () async {
    setupRepository();
    await repo.command('prepareCohort', {});
    await repo.save('students', null, {'name': 'طالب محفوظ'});
    final backup = await repo.backup();
    await expectLater(
      repo.command('startNewCohort', {'confirmation': 'خطأ'}),
      throwsStateError,
    );
    expect((await repo.list('students')).records.length, 1);
    final empty = PreviewRepository();
    await empty.command('prepareCohort', {});
    await empty.restore(backup);
    expect((await empty.list('students')).records.single.title, 'طالب محفوظ');
    await expectLater(empty.restore(backup), throwsStateError);
  });
  testWidgets(
    'first student needs only a name and enters attendance automatically',
    (tester) async {
      setupRepository();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const GenuisApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('فتح السجل المحلي'));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.text('إضافة أول طالب')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('إضافة أول طالب'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'طالب جديد');
      await tester.tap(find.text('إضافة'));
      await tester.pumpAndSettle();
      expect((await repo.list('students')).records.single.title, 'طالب جديد');
      expect((await repo.list('enrollments')).records.length, 1);
      await Scrollable.ensureVisible(
        tester.element(find.text('تسجيل حضور اليوم')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('تسجيل حضور اليوم'));
      await tester.pumpAndSettle();
      expect(find.text('طالب جديد'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'new cohort cancellation preserves students and multiple exams work',
    (tester) async {
      setupRepository();
      await repo.command('prepareCohort', {});
      await repo.save('students', null, {'name': 'طالب محفوظ'});
      await repo.save('exams', 'quiz1', {
        'title': 'كويز ١',
        'date': '2026-11-01',
        'maxScore': 10,
      });
      await repo.save('exams', 'midterm', {
        'title': 'امتحان شهري',
        'date': '2026-12-01',
        'maxScore': 100,
      });
      await tester.pumpWidget(const GenuisApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('فتح السجل المحلي'));
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(AppShell)));
      router.go('/grades');
      await tester.pumpAndSettle();
      expect(find.text('امتحانات وكويزات'), findsWidgets);
      expect(find.text('جديد'), findsOneWidget);
      expect(find.text('امتحان شهري'), findsWidgets);
      await tester.tap(find.byKey(const Key('workflow-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إضافة امتحان/كويز'));
      await tester.pumpAndSettle();
      expect(find.text('الاسم (امتحان أو كويز)'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('workflow-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إدارة الامتحانات والكويزات'));
      await tester.pumpAndSettle();
      expect(find.text('كويز ١'), findsWidgets);
      expect(find.text('امتحان شهري'), findsWidgets);
      await tester.tap(find.widgetWithText(TextButton, 'تم'));
      await tester.pumpAndSettle();
      router.go('/settings');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('بدء دفعة جديدة'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('بدء دفعة جديدة'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'حذف الدفعة والبدء من جديد'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('الاحتفاظ بالدفعة'));
      await tester.pumpAndSettle();
      expect((await repo.list('students')).records.length, 1);
      expect(
        (await repo.list('exams')).records.where((r) => !r.archived).length,
        2,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'manage homework edits removes and restores without losing its record',
    (tester) async {
      setupRepository();
      await repo.command('prepareCohort', {});
      await repo.save('homework', 'task1', {
        'title': 'واجب قديم',
        'dueDate': '2026-11-14',
        'maxScore': 10,
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const GenuisApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('فتح السجل المحلي'));
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(AppShell))).go('/homework');
      await tester.pumpAndSettle();
      expect(find.text('واجب قديم'), findsWidgets);
      await tester.tap(find.byKey(const Key('workflow-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تعديل الواجب'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'واجب معدل');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'حفظ'),
        ),
      );
      await tester.pumpAndSettle();
      expect((await repo.get('homework', 'task1'))!.title, 'واجب معدل');
      await tester.tap(find.byKey(const Key('workflow-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إدارة الواجبات'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'إزالة'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'إزالة'));
      await tester.pumpAndSettle();
      expect((await repo.get('homework', 'task1'))!.archived, isTrue);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('المُزالون').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'استعادة'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'استعادة'));
      await tester.pumpAndSettle();
      expect((await repo.get('homework', 'task1'))!.archived, isFalse);
      expect((await repo.list('homework')).records.length, 1);
      await tester.tap(find.widgetWithText(TextButton, 'تم'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('جديد'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'واجب جديد');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'حفظ'),
        ),
      );
      await tester.pumpAndSettle();
      expect((await repo.list('homework')).records.length, 2);

      expect(tester.takeException(), isNull);
    },
  );
}
