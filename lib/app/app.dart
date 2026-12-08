import '../features/academic/presentation/calendar_page.dart';
import '../features/cohort/presentation/cohort_home.dart';
import '../features/cohort/presentation/month_report.dart';
import '../features/cohort/presentation/session_log.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/auth_repository.dart';
import '../features/auth/presentation/auth_cubit.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/records/presentation/records_page.dart';
import '../features/academic/presentation/workflow_page.dart';
import '../features/reports/presentation/report_page.dart';
import '../features/points/presentation/points_page.dart';
import '../features/activity/presentation/history_page.dart';
import '../features/students/presentation/student_profile.dart';
import '../features/cohort/presentation/cohort_settings.dart';
import '../core/widgets/async_action.dart';
import 'theme/app_theme.dart';
import 'shell.dart';

class GenuisApp extends StatefulWidget {
  const GenuisApp({super.key});
  @override
  State<GenuisApp> createState() => _GenuisAppState();
}

class _GenuisAppState extends State<GenuisApp> {
  late final AuthCubit auth;
  late final _RouterRefresh refresh;
  late final GoRouter router;
  @override
  void initState() {
    super.initState();
    auth = AuthCubit(GetIt.I<AuthRepository>());
    refresh = _RouterRefresh(auth.stream);
    router = GoRouter(
      initialLocation: '/dashboard',
      refreshListenable: refresh,
      redirect: (_, state) {
        if ([
          '/academicYears',
          '/groups',
          '/terms',
          '/enrollments',
        ].contains(state.matchedLocation)) {
          return '/dashboard';
        }
        if (state.matchedLocation == '/exams' ||
            state.matchedLocation == '/exam') {
          return '/grades';
        }
        final loggedIn = auth.state.signedIn;
        if (!loggedIn) {
          return state.matchedLocation == '/login' ? null : '/login';
        }
        if (state.matchedLocation == '/login') return '/dashboard';
        return null;
      },
      routes: [
        GoRoute(path: '/login', builder: (_, s) => const LoginPage()),
        ShellRoute(
          builder: (c, s, child) =>
              AppShell(location: s.uri.path, child: child),
          routes: [
            GoRoute(path: '/dashboard', builder: (_, s) => const CohortHome()),
            for (final collection in [
              'students',
              'groups',
              'academicYears',
              'terms',
              'enrollments',
              'sessions',
              'badges',
              'rewards',
            ])
              GoRoute(
                path: '/$collection',
                builder: (_, s) => RecordsPage(collection: collection),
              ),
            GoRoute(
              path: '/students/:id',
              builder: (_, s) => StudentProfile(id: s.pathParameters['id']!),
            ),
            GoRoute(
              path: '/calendar',
              builder: (_, s) => const SessionCalendar(),
            ),
            GoRoute(
              path: '/attendance',
              builder: (_, s) => WorkflowPage(
                initialId: s.uri.queryParameters['source'],
                initialMode: 'attendance',
                lockMode: true,
              ),
            ),
            GoRoute(
              path: '/homework',
              builder: (_, s) =>
                  const WorkflowPage(initialMode: 'homework', lockMode: true),
            ),
            GoRoute(
              path: '/grades',
              builder: (_, s) =>
                  const WorkflowPage(initialMode: 'exam', lockMode: true),
            ),
            GoRoute(
              path: '/sessions',
              builder: (_, s) => const SessionLogPage(),
            ),
            GoRoute(path: '/month', builder: (_, s) => const MonthReportPage()),
            GoRoute(path: '/board', builder: (_, s) => const MonthReportPage()),
            GoRoute(path: '/points', builder: (_, s) => const PointsPage()),
            GoRoute(
              path: '/leaderboard',
              builder: (_, s) => const MonthReportPage(),
            ),
            GoRoute(
              path: '/activity',
              builder: (_, s) => const HistoryPage(collection: 'activities'),
            ),
            GoRoute(
              path: '/notifications',
              builder: (_, s) => const HistoryPage(collection: 'notifications'),
            ),
            GoRoute(path: '/reports', builder: (_, s) => const ReportPage()),
            GoRoute(
              path: '/settings',
              builder: (_, s) => const CohortSettings(),
            ),
          ],
        ),
      ],
      errorBuilder: (c, s) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => c.go('/dashboard'),
            child: const Text('الصفحة غير موجودة • العودة للرئيسية'),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    router.dispose();
    refresh.dispose();
    auth.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: auth),
      BlocProvider(create: (_) => ActionCubit()),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'جينيس | إدارة الطلاب',
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.dark,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  );
}

class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Stream<dynamic> stream) {
    subscription = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<dynamic> subscription;
  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }
}
