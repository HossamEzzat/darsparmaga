import 'dart:async';

import 'package:get_it/get_it.dart';

import '../core/domain/school_repository.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_cubit.dart';
import '../features/search/presentation/search_dialog.dart';
import '../core/widgets/async_action.dart';

const navigation = <({String route, String label, IconData icon})>[
  (
    route: '/dashboard',
    label: 'لوحة التحكم',
    icon: Icons.space_dashboard_outlined,
  ),
  (route: '/students', label: 'الطلاب', icon: Icons.people_outline),
  (route: '/groups', label: 'المجموعات', icon: Icons.workspaces_outline),
  (
    route: '/enrollments',
    label: 'عضوية المجموعات',
    icon: Icons.group_add_outlined,
  ),
  (
    route: '/academicYears',
    label: 'الأعوام الدراسية',
    icon: Icons.calendar_month_outlined,
  ),

  (route: '/terms', label: 'الفصول الدراسية', icon: Icons.date_range_outlined),
  (route: '/sessions', label: 'الحصص والدروس', icon: Icons.menu_book_outlined),
  (route: '/calendar', label: 'التقويم', icon: Icons.calendar_today_outlined),
  (
    route: '/attendance',
    label: 'الحضور والتقييم',
    icon: Icons.fact_check_outlined,
  ),
  (route: '/exams', label: 'الاختبارات', icon: Icons.assignment_outlined),
  (route: '/homework', label: 'الواجبات', icon: Icons.task_outlined),
  (route: '/points', label: 'إدارة النقاط', icon: Icons.stars_outlined),
  (route: '/leaderboard', label: 'المتصدرون', icon: Icons.leaderboard_outlined),
  (route: '/badges', label: 'الشارات', icon: Icons.workspace_premium_outlined),
  (route: '/rewards', label: 'المكافآت', icon: Icons.redeem_outlined),
  (route: '/activity', label: 'سجل النشاط', icon: Icons.history),
  (route: '/reports', label: 'التقارير', icon: Icons.bar_chart_outlined),
  (
    route: '/notifications',
    label: 'التنبيهات',
    icon: Icons.notifications_outlined,
  ),
  (route: '/settings', label: 'الإعدادات', icon: Icons.settings_outlined),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool collapsed = false;
  String sync = 'جارٍ التحقق من الاتصال';
  StreamSubscription<String>? subscription;
  @override
  void initState() {
    super.initState();
    subscription = GetIt.I<SchoolRepository>().syncStatus.listen(
      (v) {
        if (mounted) setState(() => sync = v);
      },
      onError: (_) {
        if (mounted) setState(() => sync = 'تعذر التحقق من الاتصال');
      },
    );
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  Widget menu(bool compact, bool drawer) => SizedBox(
    width: compact ? 84 : 256,
    child: Material(
      color: const Color(0xFF101929),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.code_rounded,
                  size: 34,
                  color: Color(0xFF818CF8),
                ),
                if (!compact) ...[
                  const SizedBox(width: 12),
                  const Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'جينيس',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 25,
                          ),
                        ),
                        Text(
                          'كل طالب، فرصة جديدة',
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(10),
              children: [
                for (final item in navigation)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Tooltip(
                      message: item.label,
                      child: ListTile(
                        selected:
                            widget.location == item.route ||
                            (item.route == '/students' &&
                                widget.location.startsWith('/students/')),
                        selectedTileColor: const Color(0xFF242D50),
                        selectedColor: const Color(0xFFA5B4FC),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        leading: Icon(item.icon, size: 22),
                        title: compact
                            ? null
                            : Text(
                                item.label,
                                style: const TextStyle(fontSize: 13),
                              ),
                        onTap: () {
                          if (drawer) Navigator.pop(context);
                          context.go(item.route);
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!compact)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'م. حسام عزت\nمدرس البرمجة',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1050;
    final preview = context.watch<AuthCubit>().state.preview;
    return Scaffold(
      drawer: wide ? null : Drawer(child: menu(false, true)),
      appBar: AppBar(
        leading: wide
            ? IconButton(
                tooltip: 'طي القائمة',
                onPressed: () => setState(() => collapsed = !collapsed),
                icon: const Icon(Icons.menu),
              )
            : null,
        title: Text(
          navigation
                  .where((n) => n.route == widget.location)
                  .firstOrNull
                  ?.label ??
              'ملف الطالب',
          style: const TextStyle(fontSize: 18),
        ),
        actions: [
          Tooltip(
            message: sync,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                sync == 'متصل بالسحابة'
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_outlined,
                color: sync == 'متصل بالسحابة'
                    ? Colors.tealAccent
                    : Colors.amber,
                size: 20,
              ),
            ),
          ),
          IconButton(
            tooltip: 'البحث العام',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const SearchDialog(),
            ),
            icon: const Icon(Icons.search),
          ),
          IconButton(
            tooltip: 'التنبيهات',
            onPressed: () => context.go('/notifications'),
            icon: const Icon(Icons.notifications_none),
          ),
          PopupMenuButton<String>(
            tooltip: 'حساب المعلم',
            icon: const CircleAvatar(
              radius: 17,
              child: Text('ح', style: TextStyle(fontSize: 15)),
            ),
            onSelected: (_) async {
              if (await confirm(context, 'تسجيل الخروج من التطبيق؟') &&
                  context.mounted) {
                await context.read<AuthCubit>().logout();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(enabled: false, child: Text('م. حسام عزت')),
              const PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Row(
        children: [
          if (wide) menu(collapsed, false),
          Expanded(
            child: Column(
              children: [
                if (!preview &&
                    const bool.fromEnvironment('CLOUD_SERVICES_PENDING'))
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'خدمات الحفظ السحابي قيد التفعيل؛ لم يكتمل التشغيل السحابي بعد.',
                    ),
                  ),
                if (preview)
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF38301D),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: const Text(
                      'سجل محلي على هذا الجهاز • لا يُزامَن مع السحابة • البيانات تبقى بعد إعادة فتح التطبيق',
                      style: TextStyle(color: Color(0xFFFBD38D), fontSize: 12),
                    ),
                  ),
                BlocBuilder<ActionCubit, bool>(
                  builder: (_, busy) => busy
                      ? const LinearProgressIndicator(minHeight: 2)
                      : const SizedBox(height: 2),
                ),
                Expanded(child: widget.child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
