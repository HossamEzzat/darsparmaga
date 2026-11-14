import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:darsparmaga/app/shell.dart';
import 'package:darsparmaga/app/app.dart';
import 'package:darsparmaga/core/data/preview_repository.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/features/auth/data/firebase_auth_repository.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';

void main() {
  setUp(() {
    GetIt.I.registerSingleton<AuthRepository>(PreviewAuthRepository());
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
      expect(find.text('استكشاف الواجهة'), findsOneWidget);
      final context = tester.element(find.text('استكشاف الواجهة'));
      expect(Directionality.of(context), TextDirection.rtl);
      expect(Theme.of(context).brightness, Brightness.dark);
      await tester.tap(find.text('استكشاف الواجهة'));
      await tester.pumpAndSettle();
      expect(find.text('مساحة إنجازك'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (width < 1050) {
        await tester.tap(find.byTooltip('فتح قائمة التنقل'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('الطلاب').last);
      await tester.pumpAndSettle();
      expect(find.text('إضافة طالب'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('إضافة طالب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(find.text('هذا الحقل مطلوب'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.byType(AppShell)));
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
