import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/ui_kit.dart';

class FollowBoardPage extends StatefulWidget {
  const FollowBoardPage({super.key});
  @override
  State<FollowBoardPage> createState() => _FollowBoardPageState();
}

class _FollowBoardPageState extends State<FollowBoardPage> {
  Map<String, dynamic>? data;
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
      final board = await repo.query('teacherBoard', {'month': month});
      if (!mounted) return;
      setState(() {
        data = board;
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

  Future<void> shiftMonth(int delta) async {
    final parts = month.split('-');
    final next = DateTime(int.parse(parts[0]), int.parse(parts[1]) + delta, 1);
    setState(() {
      month =
          '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}';
    });
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = (data?['ranking'] as List?)?.cast<Map>() ?? const [];
    final top = (data?['topThree'] as List?)?.cast<Map>() ?? const [];
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
        children: [
          const PageHeader(
            title: 'الترتيب واستحقاق الشهر',
            subtitle:
                'الشهر من يوم ١ إلى يوم ١ التالي. أكثر من نصف حصص الشهر = شهر كامل للدفع مع السنتر.',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'الشهر السابق',
                    onPressed: busy ? null : () => shiftMonth(-1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          month,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text(
                          'اختر الشهر للمراجعة',
                          style: TextStyle(fontSize: 12, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'الشهر التالي',
                    onPressed: busy ? null : () => shiftMonth(1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: 'تحديث',
                    onPressed: busy ? null : load,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (busy && data == null) const LoadingBlock(),
          if (error != null) ErrorBlock(message: error!, onRetry: load),
          if (data != null) ...[
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                StatCard(
                  value: '${data!['activeStudents']}',
                  label: 'طلاب فعليون',
                  icon: Icons.people_outline,
                ),
                StatCard(
                  value: '${data!['sessionCount']}',
                  label: 'حصص الشهر',
                  icon: Icons.event_available_outlined,
                ),
                StatCard(
                  value: '${data!['fullMonthCount']}',
                  label: 'استحقاق شهر كامل',
                  icon: Icons.verified,
                  color: success,
                ),
                StatCard(
                  value: '${data!['halfMonthCount']}',
                  label: 'نص شهر',
                  icon: Icons.timelapse,
                  color: warning,
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'أفضل ٣ طلاب هذا الشهر',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (top.isEmpty)
              const EmptyState(
                icon: Icons.emoji_events_outlined,
                title: 'لا بيانات كافية',
                message: 'لا بيانات كافية بعد لهذا الشهر.',
              )
            else
              for (final row in top)
                RankTile(
                  rank: row['rank'] as int? ?? 0,
                  name: '${row['name']}',
                  subtitle:
                      'حضور ${row['present']}/${row['sessionCount']} • واجبات ${row['homeworkSubmitted']}',
                  highlight: row['rank'] == 1,
                  onTap: () => context.go('/students/${row['studentId']}'),
                ),
            const SizedBox(height: 16),
            Text(
              'ترتيب المجموعة',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              const EmptyState(
                icon: Icons.leaderboard_outlined,
                title: 'لا ترتيب بعد',
                message: 'أضف طلابًا وسجّل حضورًا ليظهر الترتيب.',
              )
            else
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: surfaceRaised,
                        child: Text(
                          '#${row['rank']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      title: Text(
                        '${row['name']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'حضور ${(row['attendanceRate'] as num?)?.toStringAsFixed(0) ?? '—'}% • '
                        'امتحان ${(row['examAverage'] as num?)?.toStringAsFixed(0) ?? '—'}',
                      ),
                      trailing: PaymentBadge(label: '${row['payment']}'),
                      onTap: () =>
                          context.go('/students/${row['studentId']}'),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
