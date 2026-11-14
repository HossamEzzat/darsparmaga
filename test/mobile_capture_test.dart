import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:darsparmaga/app/app.dart';
import 'package:darsparmaga/core/data/preview_repository.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';
import 'package:darsparmaga/features/auth/data/firebase_auth_repository.dart';

void main() {
  const destination = String.fromEnvironment('SCREENSHOT_DIR');
  testWidgets('mobile dashboard visual capture', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final loader = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    GetIt.I.registerSingleton<AuthRepository>(PreviewAuthRepository());
    GetIt.I.registerSingleton<SchoolRepository>(PreviewRepository());
    addTearDown(() => GetIt.I.reset());
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(key: boundary, child: const GenuisApp()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('استكشاف الواجهة'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    if (destination.isNotEmpty) {
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$destination/genuis-mobile.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });
}
