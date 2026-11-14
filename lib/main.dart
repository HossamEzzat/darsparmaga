import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/theme/app_theme.dart';
import 'core/di/bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await configureDependencies();
    runApp(const GenuisApp());
  } catch (_) {
    runApp(
      MaterialApp(
        theme: buildTheme(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'تعذر تهيئة التطبيق. راجع إعدادات Firebase واتصال الإنترنت ثم أعد تحميل الصفحة.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
