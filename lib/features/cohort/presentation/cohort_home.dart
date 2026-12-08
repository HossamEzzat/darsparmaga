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
    emit(CohortState(data: state.data, busy: true));
    try {
      await repo.command('prepareCohort', {});
      await repo.command('captureMonthReport', {});
      final data = await repo.query('teacherBoard', {});
      if (!isClosed) emit(CohortState(data: data));
    } catch (e) {
      if (!isClosed) {
        emit(CohortState(data: state.data, error: friendlyError(e)));
      }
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
              const SnackBar(content: Text('تمت إضافة الطالب إلى قائمتك')),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(friendlyError(e))));
          }
        }
      }

      Future<void> attendance() async {
        try {
          final id = await cubit.todaySession();
          if (context.mounted) context.go('/attendance?source=$id');
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(friendlyError(e))));
          }
        }
      }

      final data = state.data;
      final active = (data?['activeStudents'] as num?)?.toInt() ?? 0;
      // Today cards must never exceed the actual active roster.
      final todayPresent = active == 0
          ? 0
          : ((data?['todayPresent'] as num?)?.toInt() ?? 0).clamp(0, active);
      final todayAbsent = active == 0
          ? 0
          : ((data?['todayAbsent'] as num?)?.toInt() ?? 0).clamp(0, active);
      final todayExcused = active == 0
          ? 0
          : ((data?['todayExcused'] as num?)?.toInt() ?? 0).clamp(0, active);
      final todayUnrecorded = active == 0
          ? 0
          : (active - todayPresent - todayAbsent - todayExcused).clamp(
              0,
              active,
            );
      final census = data?['census'] as Map?;
      final announced = (census?['topThree'] as List? ?? const []).cast<Map>();
      final top = (data?['topThree'] as List? ?? []).cast<Map>();
      return RefreshIndicator(
        onRefresh: cubit.load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader(
                      title: 'متابعة طلابي',
                      subtitle: 'الصف الثاني الثانوي • برمجة بكالوريا',
                      trailing: IconButton(
                        tooltip: 'تحديث المتابعة',
                        onPressed: state.busy ? null : cubit.load,
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                    if (state.busy && data == null) const LoadingBlock(),
                    if (state.error != null)
                      ErrorBlock(message: state.error!, onRetry: cubit.load),
                    if (data != null) ...[
                      if (state.busy)
                        const LinearProgressIndicator(minHeight: 2),
                      HeroPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'دفعتك الحالية',
                                    style: TextStyle(
                                      color: accentSoft,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  cairoToday(),
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$active',
                                  style: Theme.of(context)
                                      .textTheme
                                      .displaySmall
                                      ?.copyWith(
                                        fontSize: 44,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.only(
                                    right: 12,
                                    bottom: 8,
                                  ),
                                  child: Text('طالب في مجموعتك'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Divider(height: 1),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _TodayMetric(
                                    label: 'حضروا اليوم',
                                    value: '$todayPresent',
                                    color: success,
                                  ),
                                ),
                                Container(height: 32, width: 1, color: border),
                                Expanded(
                                  child: _TodayMetric(
                                    label: 'غابوا اليوم',
                                    value: '$todayAbsent',
                                    color: warning,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              active == 0
                                  ? 'أضف طلابًا أولًا لتظهر متابعة الحضور اليوم.'
                                  : 'من $active طالب فعلي • لم يُسجّل: $todayUnrecorded • بعذر: $todayExcused',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                active == 0
                                    ? 'خطوتك الأولى'
                                    : 'جاهز لحصة اليوم؟',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                active == 0
                                    ? 'أضف اسم الطالب فقط. سيظهر تلقائيًا في الحضور والواجبات والامتحانات.'
                                    : 'افتح قائمة الطلاب، حدّد الغائب أو المتأخر، ثم احفظ الحضور.',
                              ),
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: state.busy
                                    ? null
                                    : active == 0
                                    ? add
                                    : attendance,
                                icon: Icon(
                                  active == 0
                                      ? Icons.person_add_alt
                                      : Icons.how_to_reg,
                                ),
                                label: Text(
                                  active == 0
                                      ? 'إضافة أول طالب'
                                      : 'تسجيل حضور اليوم',
                                ),
                              ),
                              if (active > 0)
                                TextButton.icon(
                                  onPressed: state.busy ? null : add,
                                  icon: const Icon(
                                    Icons.person_add_alt_outlined,
                                  ),
                                  label: const Text('إضافة طالب جديد'),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (census != null) ...[
                        const SizedBox(height: 16),
                        Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => context.go('/month'),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'تقرير ${arabicMonthLabel('${census['month']}')}',
                                    style: const TextStyle(
                                      color: accentSoft,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${census['activeStudents']} طالب نشط • ${census['trend']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(monthTrendText(census)),
                                  const SizedBox(height: 6),
                                  Text(
                                    census['lateRecorded'] == true
                                        ? 'رصد يوم ١ ${arabicDayLabel('${census['capturedOn']}')} • سُجّل ${arabicDayLabel('${census['recordedOn']}')}'
                                        : 'محفوظ من يوم ١ ${arabicDayLabel('${census['capturedOn']}')}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Text(
                        'الأساسي',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      SectionCard(
                        icon: Icons.event_note_outlined,
                        title: 'سجل الحصص',
                        subtitle: 'أنشئ حصة أو ارجع لحضور أي يوم',
                        onTap: () => context.go('/sessions'),
                      ),
                      const SizedBox(height: 10),
                      SectionCard(
                        icon: Icons.calendar_month_outlined,
                        title: 'تقرير أول الشهر',
                        subtitle: 'الطلاب النشطون، الزيادة أو النقص، والتوب ٣',
                        onTap: () => context.go('/month'),
                      ),
                      const SizedBox(height: 10),
                      SectionCard(
                        icon: Icons.people_outline,
                        title: 'الطلاب',
                        subtitle: 'الأسماء وملف كل طالب',
                        onTap: () => context.go('/students'),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'واجبات وامتحانات',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      SectionCard(
                        icon: Icons.task_alt,
                        title: 'الواجبات',
                        subtitle: 'من سلّم ومن لم يسلّم',
                        onTap: () => context.go('/homework'),
                      ),
                      const SizedBox(height: 10),
                      SectionCard(
                        icon: Icons.grade_outlined,
                        title: 'الامتحانات',
                        subtitle: 'كويز أو امتحان ودرجاته',
                        onTap: () => context.go('/grades'),
                      ),
                      if (announced.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          'توب ٣ بداية الشهر',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          rankingScoreRule,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        for (final row in announced)
                          RankTile(
                            rank: (row['rank'] as num?)?.toInt() ?? 0,
                            name: '${row['name']}',
                            subtitle: _homeRankSubtitle(row),
                            highlight: row['rank'] == 1,
                            onTap: () =>
                                context.go('/students/${row['studentId']}'),
                          ),
                      ] else if (top.any(
                        (row) => (row['score'] as num? ?? 0) > 0,
                      )) ...[
                        const SizedBox(height: 20),
                        Text(
                          'توب ٣ هذا الشهر حتى الآن',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          rankingScoreRule,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        for (final row in top.where(
                          (row) => (row['score'] as num? ?? 0) > 0,
                        ))
                          RankTile(
                            rank: (row['rank'] as num?)?.toInt() ?? 0,
                            name: '${row['name']}',
                            subtitle: _homeRankSubtitle(row),
                            highlight: row['rank'] == 1,
                            onTap: () =>
                                context.go('/students/${row['studentId']}'),
                          ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

String _homeRankSubtitle(Map row) {
  final score = row['evaluationGrade'] ?? row['score'];
  final scoreText = score is num ? ' • تقييم ${score.toStringAsFixed(0)}%' : '';
  return 'حضر ${row['present']} من ${row['sessionCount']} • ${row['payment']}$scoreText';
}

class _TodayMetric extends StatelessWidget {
  const _TodayMetric({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color),
      ),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );
}
