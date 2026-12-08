import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/domain/record.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/async_action.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../records/presentation/record_editor.dart';
import '../data/student_report.dart';

class StudentState {
  const StudentState({
    this.student,
    this.summary = const [],
    this.yearName,
    this.board,
    this.error,
    this.busy = false,
  });
  final SchoolRecord? student;
  final List<List<String>> summary;
  final String? yearName;
  final Map<String, dynamic>? board;
  final String? error;
  final bool busy;
}

class StudentCubit extends Cubit<StudentState> {
  StudentCubit(this.repo) : super(const StudentState());
  final SchoolRepository repo;

  Future<void> load(String id) async {
    emit(const StudentState(busy: true));
    try {
      await repo.command('prepareCohort', {});
      final student = await repo.get('students', id);
      if (student == null) {
        emit(const StudentState(error: 'الطالب غير موجود'));
        return;
      }
      final settings = await repo.get('settings', 'general');
      final yearId = settings?.text('currentYearId');
      List<List<String>> summary = const [];
      String? yearName;
      if (yearId != null && yearId.isNotEmpty) {
        final report = await StudentReportService(repo).load(id, yearId);
        summary = report.sections['ملخص الأداء'] ?? const [];
        yearName = report.year;
      }
      final teacherBoard = await repo.query('teacherBoard', {});
      final row = ((teacherBoard['ranking'] as List?) ?? const [])
          .whereType<Map>()
          .map((r) => Map<String, dynamic>.from(r))
          .where((r) => r['studentId'] == id)
          .firstOrNull;
      if (!isClosed) {
        emit(
          StudentState(
            student: student,
            summary: summary,
            yearName: yearName,
            board: row,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) emit(StudentState(error: friendlyError(e)));
    }
  }

  Future<void> save(String id, Map<String, dynamic> data) async {
    await repo.save('students', id, data);
    await load(id);
  }
}

class StudentProfile extends StatelessWidget {
  const StudentProfile({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => StudentCubit(GetIt.I<SchoolRepository>())..load(id),
    child: _ProfileBody(id: id),
  );
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.id});
  final String id;

  String metric(List<List<String>> summary, String label) {
    final row = summary.where((r) => r.length > 2 && r[1] == label).firstOrNull;
    return row == null ? '—' : row[2];
  }

  String _gradeText(Object? value) {
    if (value == null || value == '—' || value == 'لا توجد بيانات') return '—';
    if (value is num) return '${value.toStringAsFixed(0)}%';
    final text = '$value';
    if (text.endsWith('%')) return text;
    final number = num.tryParse(text);
    return number == null ? text : '${number.toStringAsFixed(0)}%';
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<StudentCubit, StudentState>(
    builder: (context, state) {
      final student = state.student;
      final board = state.board;
      return RefreshIndicator(
        onRefresh: () => context.read<StudentCubit>().load(id),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
          children: [
            if (state.busy && student == null) const LoadingBlock(),
            if (state.error != null)
              ErrorBlock(
                message: state.error!,
                onRetry: () => context.read<StudentCubit>().load(id),
              ),
            if (student != null) ...[
              PageHeader(
                title: student.title,
                subtitle: student.archived
                    ? 'مُزال من المجموعة • يمكن استعادته'
                    : 'لوحة أداء الطالب${state.yearName == null ? '' : ' • ${state.yearName}'}',
                trailing: Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final data = await showDialog<Map<String, dynamic>>(
                          context: context,
                          builder: (_) => RecordEditor(
                            module: moduleFor('students'),
                            record: student,
                          ),
                        );
                        if (data == null || !context.mounted) return;
                        await perform(
                          context,
                          () => context.read<StudentCubit>().save(id, data),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('تعديل'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final removing = !student.archived;
                        final ok = await confirm(
                          context,
                          removing
                              ? 'إزالة «${student.title}» من المجموعة؟\nسيُحتفظ بسجله ويمكن استعادته لاحقًا.'
                              : 'استعادة «${student.title}» إلى المجموعة؟',
                          confirmLabel: removing ? 'إزالة' : 'استعادة',
                          destructive: removing,
                        );
                        if (!ok || !context.mounted) return;
                        final saved = await perform(
                          context,
                          () => context.read<StudentCubit>().save(id, {
                            ...student.data,
                            'status': removing ? 'archived' : 'active',
                          }),
                        );
                        if (saved && removing && context.mounted) {
                          context.go('/students');
                        }
                      },
                      icon: Icon(
                        student.archived
                            ? Icons.person_add_alt
                            : Icons.person_remove_outlined,
                      ),
                      label: Text(student.archived ? 'استعادة' : 'إزالة'),
                    ),
                  ],
                ),
              ),
              HeroPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.text('code').isEmpty
                          ? 'طالب في المجموعة'
                          : 'الكود ${student.text('code')}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        if (board != null) ...[
                          InfoChip(
                            label: 'الترتيب #${board['rank']}',
                            icon: Icons.emoji_events_outlined,
                            color: warning,
                          ),
                          PaymentBadge(label: '${board['payment']}'),
                          InfoChip(
                            label:
                                'حضور ${board['present']}/${board['sessionCount']}',
                            icon: Icons.how_to_reg,
                            color: success,
                          ),
                        ] else
                          const InfoChip(
                            label: 'لا بيانات ترتيب لهذا الشهر بعد',
                            icon: Icons.info_outline,
                          ),
                      ],
                    ),
                    if (board != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        attendanceMonthRule,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'تقييم الطالب',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                rankingScoreRule,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              if (state.busy)
                const LoadingBlock(label: 'تحميل التقرير…')
              else if (state.summary.isEmpty && board == null)
                const EmptyState(
                  icon: Icons.insights_outlined,
                  title: 'لا ملخص بعد',
                  message: 'سجّل حضورًا أو درجات ليظهر تقرير الطالب هنا.',
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    StatCard(
                      value: _gradeText(
                        board?['evaluationGrade'] ??
                            metric(state.summary, 'التقييم الإجمالي %'),
                      ),
                      label: 'التقييم الإجمالي',
                      icon: Icons.emoji_events_outlined,
                      color: warning,
                    ),
                    StatCard(
                      value: _gradeText(
                        board?['attendanceGrade'] ??
                            metric(state.summary, 'درجة الحضور %'),
                      ),
                      label: 'درجة الحضور',
                      icon: Icons.how_to_reg,
                      color: success,
                    ),
                    StatCard(
                      value: _gradeText(
                        board?['homeworkGrade'] ??
                            metric(state.summary, 'درجة الواجب %'),
                      ),
                      label: 'درجة الواجب',
                      icon: Icons.task_alt,
                    ),
                    StatCard(
                      value: _gradeText(
                        board?['formGrade'] ??
                            metric(state.summary, 'درجة شكل الواجب %'),
                      ),
                      label: 'درجة شكل الواجب',
                      icon: Icons.draw_outlined,
                      color: accentSoft,
                    ),
                    StatCard(
                      value: _gradeText(
                        board?['examAverage'] ??
                            metric(state.summary, 'درجة الامتحان %'),
                      ),
                      label: 'درجة الامتحان',
                      icon: Icons.grade_outlined,
                    ),
                    StatCard(
                      value: metric(state.summary, 'عدد الغياب'),
                      label: 'الغياب',
                      icon: Icons.cancel_outlined,
                      color: danger,
                    ),
                  ],
                ),
              const SizedBox(height: 24),
              Text(
                'تفاصيل الملخص',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    for (final row in state.summary)
                      if (row.length > 2)
                        ListTile(
                          title: Text(row[1]),
                          trailing: Text(
                            row[2],
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: accentSoft,
                            ),
                          ),
                        ),
                    if (state.summary.isEmpty)
                      const ListTile(
                        title: Text('لا بيانات تفصيلية لهذا العام بعد'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                icon: Icons.groups_outlined,
                title: 'تقرير المجموعة',
                subtitle: 'لوحة مؤشرات المجموعة ككل',
                onTap: () => context.go('/reports'),
              ),
              const SizedBox(height: 10),
              SectionCard(
                icon: Icons.leaderboard_outlined,
                title: 'الترتيب والدفع',
                subtitle: 'ترتيب الشهر واستحقاق السنتر',
                onTap: () => context.go('/board'),
              ),
            ],
          ],
        ),
      );
    },
  );
}
