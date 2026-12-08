import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/ui_kit.dart';

class MonthReportPage extends StatefulWidget {
  const MonthReportPage({super.key});
  @override
  State<MonthReportPage> createState() => _MonthReportPageState();
}

class _MonthReportPageState extends State<MonthReportPage> {
  Map<String, dynamic>? report;
  Map<String, dynamic>? board;
  String? error;
  bool busy = true;
  late String month;

  @override
  void initState() {
    super.initState();
    month = cairoToday().substring(0, 7);
    load();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repo = GetIt.I<SchoolRepository>();
      await repo.command('prepareCohort', {});
      await repo.command('captureMonthReport', {});
      final summary = await repo.query('monthReport', {});
      final commitment = await repo.query('teacherBoard', {'month': month});
      if (!mounted) return;
      setState(() {
        report = summary;
        board = commitment;
        busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = friendlyError(e);
        busy = false;
      });
    }
  }

  Future<void> moveMonth(int delta) async {
    setState(() => month = shiftMonth(month, delta));
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final census = report?['census'] as Map?;
    final history = (report?['history'] as List?)?.cast<Map>() ?? const [];
    final top = (census?['topThree'] as List?)?.cast<Map>() ?? const [];
    final rows = (board?['ranking'] as List?)?.cast<Map>() ?? const [];
    final live = (report?['liveActive'] as num?)?.toInt();
    final frozen = (census?['activeStudents'] as num?)?.toInt();
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const PageHeader(
                    title: 'تقرير أول الشهر',
                    subtitle: 'عدد الطلاب النشطين في المجموعة، وهل العدد زاد أم قل أم ثبت.',
                  ),
                  if (busy && report == null) const LoadingBlock(),
                  if (error != null) ErrorBlock(message: error!, onRetry: load),
                  if (census != null) ...[
                    _CensusCard(
                      census: census,
                      liveActive: live,
                      frozen: frozen,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'توب ٣ عند بداية الشهر',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'ترتيب شهر ${arabicMonthLabel('${census['previousMonth']}')}، ويظهر مع رصد يوم ١.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      census['rankingRule'] as String? ??
                          report?['rankingRule'] as String? ??
                          rankingScoreRule,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    if (top.isEmpty)
                      const EmptyState(
                        icon: Icons.emoji_events_outlined,
                        title: 'لا ترتيب للشهر السابق',
                        message: 'سيظهر التوب ٣ بعد شهر فيه حضور أو درجات.',
                      )
                    else
                      for (final row in top)
                        RankTile(
                          rank: (row['rank'] as num?)?.toInt() ?? 0,
                          name: '${row['name']}',
                          subtitle: _rankSubtitle(row),
                          highlight: row['rank'] == 1,
                          onTap: () =>
                              context.go('/students/${row['studentId']}'),
                        ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'التزام ${arabicMonthLabel(month)}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    board?['attendanceRule'] as String? ?? attendanceMonthRule,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'الشهر السابق',
                          onPressed: busy ? null : () => moveMonth(-1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                        Expanded(
                          child: Text(
                            arabicMonthLabel(month),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'الشهر التالي',
                          onPressed: busy ? null : () => moveMonth(1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                      ],
                    ),
                  ),
                  if (board != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CountChip(
                          '${board!['fullMonthCount']}',
                          'شهر كامل',
                          success,
                        ),
                        _CountChip(
                          '${board!['halfMonthCount']}',
                          'نص شهر',
                          warning,
                        ),
                        _CountChip(
                          '${board!['belowHalfCount']}',
                          'أقل من النص',
                          danger,
                        ),
                        _CountChip(
                          '${board!['joinedThisMonth']}',
                          'انضموا هذا الشهر',
                          accentSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (rows.isEmpty)
                      const EmptyState(
                        icon: Icons.people_outline,
                        title: 'لا طلاب في المجموعة',
                        message: 'أضف الطلاب من الرئيسية ليظهر التزامهم هنا.',
                      )
                    else
                      for (final row in rows)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              '${row['name']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              'حضر ${row['present']} من ${row['sessionCount']} حصة',
                            ),
                            trailing: PaymentBadge(label: '${row['payment']}'),
                            onTap: () =>
                                context.go('/students/${row['studentId']}'),
                          ),
                        ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'سجل أعداد الشهور',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (history.isEmpty)
                    const Text('لم يُحفظ رصد بعد.')
                  else
                    for (final row in history)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(arabicMonthLabel('${row['id']}')),
                          subtitle: Text(
                            '${row['activeStudents']} طالب نشط • ${row['trend']}'
                            '\nرُصد ${arabicDayLabel('${row['capturedOn']}')}',
                          ),
                          isThreeLine: true,
                          trailing: Text(
                            '${row['trend']}',
                            style: TextStyle(
                              color: _trendColor('${row['trend']}'),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => context.go('/reports'),
                    icon: const Icon(Icons.insights_outlined),
                    label: const Text('مؤشرات الحضور والدرجات بالتفصيل'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CensusCard extends StatelessWidget {
  const _CensusCard({
    required this.census,
    required this.liveActive,
    required this.frozen,
  });
  final Map census;
  final int? liveActive, frozen;

  @override
  Widget build(BuildContext context) {
    final trend = '${census['trend']}';
    final captured = '${census['capturedOn']}';
    final recorded = '${census['recordedOn'] ?? census['capturedOn']}';
    final late = census['lateRecorded'] == true || recorded != captured;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'رصد يوم ١',
              style: TextStyle(color: accentSoft, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '${frozen ?? '—'}',
              style: Theme.of(context).textTheme.displaySmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const Text('طالب نشط في المجموعة'),
            const SizedBox(height: 8),
            Text(
              monthTrendText(census),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _trendColor(trend).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                trend,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _trendColor(trend),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              late
                  ? 'مثبّت كرصد يوم ١ ${arabicDayLabel(captured)}، وسُجّل عند أول فتح يوم ${arabicDayLabel(recorded)}. العدد يحسب الطلاب الملتحقين حتى يوم ١ فقط.'
                  : 'العدد محفوظ من يوم ١ ${arabicDayLabel(captured)}. الطلاب الملتحقون بعده لا يدخلون هذا الرصد.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (liveActive != null &&
                frozen != null &&
                liveActive != frozen) ...[
              const SizedBox(height: 8),
              Text(
                'الآن في المجموعة: $liveActive طالب نشط.',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip(this.value, this.label, this.color);
  final String value, label;
  final Color color;
  @override
  Widget build(BuildContext context) => Chip(
    avatar: CircleAvatar(
      backgroundColor: color.withValues(alpha: 0.2),
      child: Text(
        value,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    label: Text(label),
  );
}

Color _trendColor(String trend) {
  if (trend == 'زيادة') return success;
  if (trend == 'نقص') return danger;
  if (trend == 'مستقر') return accentSoft;
  return Colors.white70;
}

String _rankSubtitle(Map row) {
  final score = row['evaluationGrade'] ?? row['score'];
  final scoreText = score is num ? ' • تقييم ${score.toStringAsFixed(0)}%' : '';
  return 'حضر ${row['present']} من ${row['sessionCount']} • ${row['payment']}$scoreText';
}
