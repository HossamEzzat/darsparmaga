import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/reference_field.dart';
import '../../../core/widgets/async_action.dart';
import '../data/export_service.dart';
import 'report_cubit.dart';
import 'student_results.dart';
import '../../activity/presentation/history_page.dart';

class ReportPage extends StatelessWidget {
  const ReportPage({
    super.key,
    this.dashboard = false,
    this.leaderboard = false,
  });
  final bool dashboard, leaderboard;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => ReportCubit(GetIt.I<SchoolRepository>()),
    child: _ReportBody(dashboard: dashboard, leaderboard: leaderboard),
  );
}

class _ReportBody extends StatefulWidget {
  const _ReportBody({required this.dashboard, required this.leaderboard});
  final bool dashboard, leaderboard;
  @override
  State<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends State<_ReportBody> {
  String? year, group;
  bool periodRanking = false;
  late DateTimeRange range;
  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    range = DateTimeRange(start: DateTime(now.year, now.month), end: now);
    WidgetsBinding.instance.addPostFrameCallback((_) => prime());
  }

  Future<void> prime() async {
    try {
      final settings = await GetIt.I<SchoolRepository>().get(
        'settings',
        'general',
      );
      final id = settings?.text('currentYearId');
      if (!mounted || id == null || id.isEmpty) return;
      setState(() => year = id);
      if (widget.dashboard || widget.leaderboard) {
        await context.read<ReportCubit>().generate(
          id,
          date(range.start),
          date(range.end),
          group: group,
        );
      }
    } catch (_) {}
  }

  String date(DateTime d) => d.toIso8601String().substring(0, 10);
  @override
  Widget build(BuildContext context) => BlocBuilder<ReportCubit, ReportState>(
    builder: (context, state) {
      final data = state.data;
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            widget.dashboard
                ? 'مساحة إنجازك'
                : widget.leaderboard
                ? 'لوحة المتصدرين'
                : 'التقارير والتحليلات',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            widget.dashboard
                ? 'مرحبًا م. حسام، تابع طلابك واتخذ الخطوة التالية.'
                : 'بيانات فعلية ضمن العام والنطاق المحدد',
            style: const TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: ReferenceField(
                      collection: 'academicYears',
                      label: 'العام الدراسي',
                      value: year,
                      onChanged: (v) => setState(() {
                        year = v;
                        group = null;
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: ReferenceField(
                      collection: 'groups',
                      label: 'المجموعة (اختياري)',
                      required: false,
                      year: year,
                      value: group,
                      onChanged: (v) => setState(() => group = v),
                    ),
                  ),
                  TextButton(
                    onPressed: group == null
                        ? null
                        : () => setState(() => group = null),
                    child: const Text('كل المجموعات'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final value = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                        initialDateRange: range,
                      );
                      if (value != null) setState(() => range = value);
                    },
                    icon: const Icon(Icons.date_range),
                    label: Text('${date(range.start)} — ${date(range.end)}'),
                  ),
                  FilledButton(
                    onPressed: year == null || state.busy
                        ? null
                        : () => context.read<ReportCubit>().generate(
                            year!,
                            date(range.start),
                            date(range.end),
                            group: group,
                          ),
                    child: const Text('عرض النتائج'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (state.busy) const LinearProgressIndicator(),
          if (state.error != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(state.error!),
              ),
            ),
          if (data == null && !state.busy && state.error == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Column(
                children: [
                  Icon(
                    Icons.insights_outlined,
                    size: 72,
                    color: Color(0xFF818CF8),
                  ),
                  SizedBox(height: 20),
                  Text('كل تقدّم يبدأ بخطوة'),
                  SizedBox(height: 8),
                  Text(
                    'أضف العام الدراسي وطلابك، ثم اختر النطاق لعرض الأداء.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              ),
            ),
          if (data != null) ...[
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _Metric(
                  'المجموعات',
                  '${data['totalGroups']}',
                  Icons.workspaces_outline,
                ),
                _Metric(
                  'الطلاب المؤرشفون',
                  '${data['archivedStudents']}',
                  Icons.archive_outlined,
                ),
                _Metric(
                  'حصص اليوم',
                  '${data['todaySessions']}',
                  Icons.today_outlined,
                ),
                _Metric(
                  'حضور اليوم',
                  '${data['todayPresent']}',
                  Icons.check_circle_outline,
                ),
                _Metric(
                  'غياب اليوم',
                  '${data['todayAbsent']}',
                  Icons.person_off_outlined,
                ),
                _Metric(
                  'طلاب العام',
                  '${data['totalStudents']}',
                  Icons.people_outline,
                ),
                _Metric(
                  'الطلاب النشطون',
                  '${data['activeStudents']}',
                  Icons.person_outline,
                ),
                _Metric(
                  'نسبة الحضور',
                  data['attendance'] == null
                      ? '—'
                      : '${(data['attendance'] as num).toStringAsFixed(1)}٪',
                  Icons.fact_check_outlined,
                ),
                _Metric(
                  'النقاط المكتسبة',
                  '${data['earned']}',
                  Icons.trending_up,
                ),
                _Metric(
                  'النقاط المخصومة',
                  '${data['deducted']}',
                  Icons.trending_down,
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (!widget.leaderboard) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('الحضور الشهري ضمن الفترة المحددة'),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 200,
                        child: BarChart(
                          BarChartData(
                            maxY: 100,
                            minY: 0,
                            titlesData: FlTitlesData(
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  interval:
                                      ((data['monthly'] as List).length / 4)
                                          .ceil()
                                          .toDouble(),
                                  getTitlesWidget: (value, meta) {
                                    final index = value.toInt() - 1;
                                    final months = data['monthly'] as List;
                                    return index >= 0 && index < months.length
                                        ? Text(
                                            (months[index]['month'] as String)
                                                .substring(2),
                                            style: const TextStyle(
                                              fontSize: 10,
                                            ),
                                          )
                                        : const SizedBox.shrink();
                                  },
                                ),
                              ),
                              topTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            barGroups: [
                              for (final item
                                  in (data['monthly'] as List).asMap().entries)
                                BarChartGroupData(
                                  x: item.key + 1,
                                  barRods: [
                                    BarChartRodData(
                                      toY:
                                          (item.value['attendance'] as num?)
                                              ?.toDouble() ??
                                          0,
                                      color: item.value['attendance'] == null
                                          ? Colors.transparent
                                          : const Color(0xFF818CF8),
                                      width:
                                          (data['monthly'] as List).length > 12
                                          ? 3
                                          : 14,
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text('طلاب يحتاجون متابعة'),
              const SizedBox(height: 12),
              if ((data['attention'] as List).isEmpty)
                const Text('لا توجد تنبيهات حضور وفق الحدود الحالية.'),
              for (final s in data['attention'] as List)
                ListTile(
                  leading: const Icon(Icons.flag_outlined, color: Colors.amber),
                  title: Text(s['name']),
                  subtitle: Text(
                    'الحضور: ${(s['attendance'] as num).toStringAsFixed(1)}٪',
                  ),
                ),
              const SizedBox(height: 24),
              const Text('الحصص القادمة'),
              for (final item in data['upcomingSessions'] as List)
                ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: Text(item['title']),
                  subtitle: Text(item['date']),
                ),
              const SizedBox(height: 24),
            ],
            if (!widget.leaderboard) ...[
              SeriesCard(
                title: 'مقارنة حضور المجموعات',
                rows: (data['groupPerformance'] as List).cast<Map>(),
                valueKey: 'attendance',
              ),
              const SizedBox(height: 20),
              for (final g in data['groupPerformance'] as List)
                ListTile(
                  title: Text(g['name']),
                  subtitle: Text(
                    'الطلاب: ${g['totalStudents']} • رصيد الأعضاء: ${g['totalPoints']}\nمتوسط نسب الطلاب في الاختبارات: ${g['examAverage'] ?? '—'}٪ • الواجبات: ${g['homework'] ?? '—'}٪',
                  ),
                ),
              SeriesCard(
                title: 'تطور نتائج الاختبارات',
                rows: (data['examTrends'] as List).cast<Map>(),
                valueKey: 'average',
              ),
              for (final exam in data['examTrends'] as List)
                ListTile(
                  title: Text(exam['name']),
                  subtitle: Text(
                    'أعلى نسبة: ${exam['highest'] ?? '—'}٪ • أقل نسبة: ${exam['lowest'] ?? '—'}٪',
                  ),
                ),
              const SizedBox(height: 20),
              if (data['pointsDistribution'] != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('توزيع أرصدة الطلاب'),
                        Text(
                          'رصيد موجب: ${data['pointsDistribution']['positive']} • رصيد صفري: ${data['pointsDistribution']['zero']} • رصيد سالب: ${data['pointsDistribution']['negative']}',
                        ),
                        if ((data['totalStudents'] as num) > 0)
                          SizedBox(
                            height: 180,
                            child: PieChart(
                              PieChartData(
                                sections: [
                                  for (final entry
                                      in (data['pointsDistribution'] as Map)
                                          .entries)
                                    if ((entry.value as num) > 0)
                                      PieChartSectionData(
                                        value: (entry.value as num).toDouble(),
                                        title: '${entry.value}',
                                        color: entry.key == 'positive'
                                            ? Colors.teal
                                            : entry.key == 'negative'
                                            ? Colors.redAccent
                                            : Colors.blueGrey,
                                        radius: 50,
                                      ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              const Text('الاختبارات القادمة'),
              for (final e in data['upcomingExams'] as List)
                ListTile(
                  title: Text(e['title']),
                  subtitle: Text(e['date']),
                  leading: const Icon(Icons.assignment_outlined),
                ),
              const SizedBox(height: 20),
              const Text('مواعيد تسليم الواجبات'),
              for (final h in data['homeworkDeadlines'] as List)
                ListTile(
                  title: Text(h['title']),
                  subtitle: Text(h['dueDate']),
                  leading: const Icon(Icons.task_outlined),
                ),
            ],
            if (!widget.leaderboard) ...[
              const SizedBox(height: 24),
              const Text('التفاعل الشهري • أعداد فعلية دون أوزان مركبة'),
              for (final row in data['monthlyEngagement'] as List? ?? [])
                Card(
                  child: ListTile(
                    title: Text(row['name']),
                    subtitle: Text(
                      'حضور: ${row['present']} • واجبات مسلّمة: ${row['submitted']}\nصافي النقاط: ${row['netPoints']} • متوسط الاختبارات: ${row['examAverage'] == null ? '—' : (row['examAverage'] as num).toStringAsFixed(1)}٪',
                    ),
                  ),
                ),
              const Text('تغيّر المراكز خلال الفترة'),
              const Text(
                'مقارنة الرصيد قبل بداية الفترة برصيد نهايتها لنفس الطلاب؛ التعادل بمعرّف الطالب.',
              ),
              for (final row in (data['rankingChanges'] as List? ?? []).take(
                20,
              ))
                ListTile(
                  title: Text(row['name']),
                  subtitle: Text(
                    'المركز السابق: ${row['previousRank']} • الحالي: ${row['rank']}',
                  ),
                  trailing: Text(
                    '${row['change'] > 0 ? '+' : ''}${row['change']}',
                  ),
                ),
            ],
            SwitchListTile(
              value: periodRanking,
              onChanged: (v) => setState(() => periodRanking = v),
              title: const Text('ترتيب الفترة المختارة حسب صافي النقاط'),
            ),
            Text(
              widget.leaderboard
                  ? 'الترتيب حسب رصيد العام الحالي'
                  : 'أفضل الطلاب',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              periodRanking
                  ? 'صافي النقاط خلال الفترة المختارة. التعادل يُحسم بمعرف الطالب.'
                  : 'التعادل يُحسم بمعرّف الطالب. الرصيد تراكمي للعام.',
              style: TextStyle(color: Colors.white54),
            ),
            for (final student
                in (data[periodRanking ? 'periodLeaderboard' : 'leaderboard']
                        as List)
                    .take(widget.leaderboard ? 500 : 5))
              ListTile(
                leading: CircleAvatar(child: Text('${student['rank']}')),
                title: Text(student['name']),
                subtitle: Text(
                  '${student['code']} • ${(student['badges'] as List? ?? []).join('، ')}',
                ),
                trailing: Text('${student['balance']} نقطة'),
              ),
            const SizedBox(height: 24),
            StudentResults(report: data),
            if (widget.dashboard)
              const SizedBox(
                height: 480,
                child: HistoryPage(collection: 'activities', embedded: true),
              ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      perform(context, () => ExportService().reportCsv(data)),
                  icon: const Icon(Icons.download),
                  label: const Text('تصدير ملف Excel متوافق'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      perform(context, () => ExportService().reportPdf(data)),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('طباعة / PDF'),
                ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.icon);
  final String label, value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 210,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF818CF8)),
            const SizedBox(height: 18),
            Text(value, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(color: Colors.white60)),
          ],
        ),
      ),
    ),
  );
}

class SeriesCard extends StatelessWidget {
  const SeriesCard({
    super.key,
    required this.title,
    required this.rows,
    required this.valueKey,
  });
  final String title, valueKey;
  final List<Map> rows;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          const SizedBox(height: 16),
          if (rows.isEmpty) const Text('لا توجد بيانات ضمن الفترة المحددة.'),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${row['name']} • ${row[valueKey] == null ? '—' : (row[valueKey] as num).toStringAsFixed(1)}٪',
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: ((row[valueKey] as num?)?.toDouble() ?? 0) / 100,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
