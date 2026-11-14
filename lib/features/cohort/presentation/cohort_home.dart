import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../records/presentation/record_editor.dart';

class CohortState {
  const CohortState({this.data, this.error, this.busy = false});
  final Map<String, dynamic>? data;
  final String? error;
  final bool busy;
}

class CohortCubit extends Cubit<CohortState> {
  CohortCubit(this.repo) : super(const CohortState());
  final SchoolRepository repo;

  Future<void> load() async {
    emit(const CohortState(busy: true));
    try {
      await repo.command('prepareCohort', {});
      final data = await repo.query('teacherBoard', {});
      if (!isClosed) emit(CohortState(data: data));
    } catch (e) {
      if (!isClosed) emit(CohortState(error: friendlyError(e)));
    }
  }

  Future<void> addStudent(Map<String, dynamic> data) async {
    await repo.save('students', null, data);
    await load();
  }

  Future<String> todaySession() async {
    final settings = (await repo.get('settings', 'general'))!;
    final date = cairoToday();
    final result = await repo.query('calendarSessions', {
      'year': settings.text('currentYearId'),
      'group': settings.text('currentGroupId'),
      'date': date,
    });
    final rows = (result['rows'] as List).where(
      (r) => r['status'] != 'archived',
    );
    if (rows.isNotEmpty) return rows.first['id'] as String;
    final id = 'today_$date';
    await repo.save('sessions', id, {
      'title': 'حصة $date',
      'date': date,
      'startTime': '09:00',
      'endTime': '10:00',
    });
    return id;
  }
}

class CohortHome extends StatelessWidget {
  const CohortHome({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CohortCubit(GetIt.I<SchoolRepository>())..load(),
    child: const _Home(),
  );
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => BlocBuilder<CohortCubit, CohortState>(
    builder: (context, state) {
      final cubit = context.read<CohortCubit>();
      Future<void> add() async {
        final result = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => RecordEditor(module: moduleFor('students')),
        );
        if (result == null) return;
        try {
          await cubit.addStudent(result);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تمت إضافة الطالب')),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(friendlyError(e))));
          }
        }
      }

      final data = state.data;
      final active = data?['activeStudents'] ?? 0;
      final top = (data?['topThree'] as List?)?.cast<Map>() ?? const [];

      return RefreshIndicator(
        onRefresh: cubit.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
          children: [
            PageHeader(
              title: 'متابعة طلابي',
              subtitle: 'صف ٢ ثانوي • برمجة بكالوريا • سجل مشترك',
              trailing: IconButton(
                tooltip: 'تحديث',
                onPressed: state.busy ? null : cubit.load,
                icon: const Icon(Icons.refresh),
              ),
            ),
            if (state.busy && data == null) const LoadingBlock(),
            if (state.error != null)
              ErrorBlock(message: state.error!, onRetry: cubit.load),
            if (data != null) ...[
              HeroPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'عدد الطلاب الفعلي الآن',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$active',
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: accentSoft,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        InfoChip(
                          label: 'حضر اليوم ${data['todayPresent']}',
                          icon: Icons.check_circle_outline,
                          color: success,
                        ),
                        InfoChip(
                          label: 'غاب ${data['todayAbsent']}',
                          icon: Icons.cancel_outlined,
                          color: danger,
                        ),
                        InfoChip(
                          label: 'مُزالون ${data['archivedStudents']}',
                          icon: Icons.person_off_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  InfoChip(
                    label: 'شهر ${data['month']}',
                    icon: Icons.calendar_month,
                  ),
                  InfoChip(
                    label: 'شهر كامل: ${data['fullMonthCount']}',
                    icon: Icons.verified,
                    color: success,
                  ),
                  InfoChip(
                    label: 'نص شهر: ${data['halfMonthCount']}',
                    icon: Icons.timelapse,
                    color: warning,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              if (active == 0)
                EmptyState(
                  icon: Icons.person_add_alt,
                  title: 'ابدأ بطلابك',
                  message:
                      'أضف اسم الطالب فقط. العدد يتحدث فورًا عند الإضافة أو الإزالة.',
                  action: FilledButton.icon(
                    onPressed: add,
                    icon: const Icon(Icons.person_add_alt),
                    label: const Text('إضافة طالب'),
                  ),
                )
              else ...[
                Text(
                  'إجراءات اليوم',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ActionTile(
                      primary: true,
                      icon: Icons.how_to_reg,
                      label: 'حضور اليوم',
                      onTap: () async {
                        try {
                          final id = await cubit.todaySession();
                          if (context.mounted) {
                            context.go('/attendance?source=$id');
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(friendlyError(e))),
                            );
                          }
                        }
                      },
                    ),
                    ActionTile(
                      icon: Icons.task_alt,
                      label: 'واجبات',
                      onTap: () => context.go('/homework'),
                    ),
                    ActionTile(
                      icon: Icons.grade_outlined,
                      label: 'درجات',
                      onTap: () => context.go('/grades'),
                    ),
                    ActionTile(
                      icon: Icons.person_add_alt,
                      label: 'إضافة طالب',
                      onTap: add,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'أفضل ٣ هذا الشهر',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/board'),
                      child: const Text('الترتيب كامل'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (top.isEmpty)
                  const EmptyState(
                    icon: Icons.emoji_events_outlined,
                    title: 'لا ترتيب بعد',
                    message: 'سجّل حضورًا أو درجات لتظهر قائمة الأفضل.',
                  )
                else
                  for (final row in top)
                    RankTile(
                      rank: row['rank'] as int? ?? 0,
                      name: '${row['name']}',
                      subtitle:
                          '${row['payment']} • حضور ${row['present']}/${row['sessionCount']}',
                      highlight: row['rank'] == 1,
                      onTap: () => context.go('/students/${row['studentId']}'),
                    ),
                const SizedBox(height: 12),
              SectionCard(
                icon: Icons.people_outline,
                title: 'كل الطلاب',
                subtitle: 'القائمة ولوحة أداء كل طالب • $active طالب',
                onTap: () => context.go('/students'),
              ),
              const SizedBox(height: 10),
              SectionCard(
                icon: Icons.insights_outlined,
                title: 'تقرير المجموعة',
                subtitle: 'مؤشرات الحضور والدرجات والنقاط على الشاشة',
                onTap: () => context.go('/reports'),
              ),
              const SizedBox(height: 10),
              SectionCard(
                icon: Icons.payments_outlined,
                title: 'الترتيب واستحقاق الدفع',
                subtitle: 'شهر كامل أو نص شهر حسب حضور أكثر من النصف',
                onTap: () => context.go('/board'),
              ),
              ],
            ],
          ],
        ),
      );
    },
  );
}
