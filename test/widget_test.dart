import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:darsparmaga/app/shell.dart';
import 'package:darsparmaga/app/app.dart';
import 'package:darsparmaga/core/data/preview_repository.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/features/auth/data/local_auth_repository.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';

void main() {
  setUp(() {
    GetIt.I.registerSingleton<AuthRepository>(LocalAuthRepository());
    GetIt.I.registerSingleton<SchoolRepository>(PreviewRepository());
  });
  tearDown(() => GetIt.I.reset());
  for (final width in [360.0, 390.0, 768.0, 1440.0]) {
    testWidgets('Arabic dark application and navigation at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const GenuisApp());
      await tester.pumpAndSettle();
      expect(find.text('فتح السجل المحلي'), findsOneWidget);
      final context = tester.element(find.text('فتح السجل المحلي'));
      expect(Directionality.of(context), TextDirection.rtl);
      expect(Theme.of(context).brightness, Brightness.dark);
      await tester.tap(find.text('فتح السجل المحلي'));
      await tester.pumpAndSettle();
      expect(find.text('متابعة طلابي'), findsOneWidget);
      // Home loads teacher board asynchronously without animated progress.
      expect(tester.takeException(), isNull);
      final router = GoRouter.of(tester.element(find.byType(AppShell)));
      router.go('/students');
      await tester.pumpAndSettle();
      expect(find.text('إضافة طالب'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('إضافة طالب').first);
      await tester.pumpAndSettle();
      expect(
        find.text('اكتب اسم الطالب فقط. الكود يُنشأ تلقائيًا.'),
        findsOneWidget,
      );
      expect(find.text('رقم الهاتف'), findsNothing);
      expect(find.text('هاتف ولي الأمر'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      for (final entry in navigation) {
        router.go(entry.route);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'route ${entry.route} at $width',
        );
      }
    });
  }
}
