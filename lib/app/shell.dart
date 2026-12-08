import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../app/theme/app_theme.dart';
import '../core/domain/school_repository.dart';
import '../core/widgets/async_action.dart';
import '../features/auth/presentation/auth_cubit.dart';
import '../features/search/presentation/search_dialog.dart';

const navigation = <({String route, String label, IconData icon})>[
  (route: '/dashboard', label: 'الرئيسية', icon: Icons.home_outlined),
  (route: '/sessions', label: 'سجل الحصص', icon: Icons.event_note_outlined),
  (route: '/students', label: 'الطلاب', icon: Icons.people_outline),
  (route: '/month', label: 'تقرير الشهر', icon: Icons.calendar_month_outlined),
  (route: '/homework', label: 'الواجبات', icon: Icons.task_alt),
  (route: '/grades', label: 'الامتحانات', icon: Icons.grade_outlined),
  (route: '/settings', label: 'الإعدادات', icon: Icons.settings_outlined),
];

const mobileTabs = <({String route, String label, IconData icon})>[
  (route: '/dashboard', label: 'الرئيسية', icon: Icons.home_outlined),
  (route: '/sessions', label: 'الحصص', icon: Icons.event_note_outlined),
  (route: '/students', label: 'الطلاب', icon: Icons.people_outline),
  (route: '/month', label: 'التقرير', icon: Icons.calendar_month_outlined),
  (route: '/settings', label: 'المزيد', icon: Icons.menu_rounded),
];

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  bool collapsed = false;
  String sync = 'جارٍ التحقق';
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

  bool selected(String route) =>
      widget.location == route ||
      (route == '/students' && widget.location.startsWith('/students/')) ||
      (route == '/sessions' && widget.location == '/attendance') ||
      (route == '/month' &&
          (widget.location == '/board' || widget.location == '/leaderboard'));

  int mobileIndex() {
    if (selected('/sessions') || widget.location == '/attendance') return 1;
    if (selected('/students')) return 2;
    if (selected('/month') ||
        widget.location == '/board' ||
        widget.location == '/leaderboard') {
      return 3;
    }
    if (widget.location == '/homework' ||
        widget.location == '/grades' ||
        widget.location == '/reports' ||
        widget.location == '/settings') {
      return 4;
    }
    return 0;
  }

  Widget menu(bool compact, bool drawer) => SizedBox(
    width: compact ? 84 : 256,
    child: Material(
      color: const Color(0xFF101929),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 16,
              24,
              compact ? 8 : 16,
              18,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(Icons.code_rounded, color: accentSoft),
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
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                          ),
                        ),
                        Text(
                          'متابعة طلاب المجموعة',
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
                    child: ListTile(
                      selected: selected(item.route),
                      selectedTileColor: const Color(0xFF242D50),
                      selectedColor: accentSoft,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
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
              ],
            ),
          ),
          if (!compact)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'م. حسام عزت\nصف ٢ ثانوي • برمجة',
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
    final title =
        navigation
            .where((n) => n.route == widget.location)
            .firstOrNull
            ?.label ??
        (widget.location.startsWith('/students/')
            ? 'ملف الطالب'
            : widget.location == '/attendance'
            ? 'حضور الحصة'
            : 'جينيس');
    return Scaffold(
      key: scaffoldKey,
      drawer: wide ? null : Drawer(child: menu(false, true)),
      appBar: AppBar(
        leading: wide
            ? IconButton(
                tooltip: collapsed ? 'توسيع القائمة' : 'طي القائمة',
                onPressed: () => setState(() => collapsed = !collapsed),
                icon: Icon(collapsed ? Icons.menu_open : Icons.menu),
              )
            : null,
        title: Text(title),
        actions: [
          Tooltip(
            message: sync,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: surfaceRaised,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Icon(
                    preview
                        ? Icons.sd_storage_outlined
                        : Icons.cloud_done_outlined,
                    color: preview ? warning : success,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    preview ? 'محلي' : 'متصل',
                    style: TextStyle(
                      fontSize: 12,
                      color: preview ? warning : success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'بحث عن طالب',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const SearchDialog(),
            ),
            icon: const Icon(Icons.search),
          ),
          PopupMenuButton<String>(
            tooltip: 'الحساب',
            icon: const CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFF242D50),
              foregroundColor: accentSoft,
              child: Text('ح', style: TextStyle(fontSize: 15)),
            ),
            onSelected: (_) async {
              if (await confirm(context, 'تسجيل الخروج؟') && context.mounted) {
                await context.read<AuthCubit>().logout();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(enabled: false, child: Text('م. حسام عزت')),
              PopupMenuItem(value: 'logout', child: Text('تسجيل الخروج')),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          if (wide) menu(collapsed, false),
          Expanded(
            child: Column(
              children: [
                if (preview)
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF38301D),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: const Text(
                      'معاينة محلية • للتشغيل المشترك استخدم الدخول السحابي',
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
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: mobileIndex(),
              onDestinationSelected: (i) {
                final route = mobileTabs[i].route;
                if (route == '/settings') {
                  scaffoldKey.currentState?.openDrawer();
                  return;
                }
                context.go(route);
              },
              destinations: [
                for (final tab in mobileTabs)
                  NavigationDestination(
                    icon: Icon(tab.icon),
                    selectedIcon: Icon(tab.icon),
                    label: tab.label,
                  ),
              ],
            ),
    );
  }
}
