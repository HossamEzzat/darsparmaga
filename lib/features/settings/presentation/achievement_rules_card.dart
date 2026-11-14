import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/domain/achievement_rules.dart';
import '../../../core/utils/errors.dart';
import '../../../core/widgets/reference_field.dart';
import 'points_rules_card.dart';

class AchievementCubit extends Cubit<RulesState> {
  AchievementCubit(this.repo) : super(const RulesState());
  final SchoolRepository repo;
  Future<void> load() async {
    emit(const RulesState(busy: true));
    try {
      final saved =
          (await repo.get('settings', 'general'))?.data['achievementRules'] ??
          [];
      if (!isClosed) emit(RulesState(rows: AchievementRules.validate(saved)));
    } catch (e) {
      if (!isClosed) emit(RulesState(error: friendlyError(e)));
    }
  }

  void update(int index, String key, dynamic value) {
    final rows = state.rows.map((r) => Map<String, dynamic>.from(r)).toList();
    rows[index][key] = value;
    emit(RulesState(rows: rows));
  }

  void add() => emit(
    RulesState(
      rows: [
        ...state.rows,
        {
          'badgeId': '',
          'metric': 'attendance',
          'enabled': false,
          'threshold': 0,
          'minimumRecords': 1,
        },
      ],
    ),
  );
  void remove(int index) =>
      emit(RulesState(rows: [...state.rows]..removeAt(index)));
  Future<void> run({String? year}) async {
    final rows = state.rows;
    emit(RulesState(rows: rows, busy: true));
    try {
      await repo.command('saveAchievementRules', {
        'achievementRules': AchievementRules.validate(rows),
      });
      if (year != null) {
        await repo.command('evaluateAchievements', {'year': year});
      }
      if (!isClosed) emit(RulesState(rows: rows, saved: true));
    } catch (e) {
      if (!isClosed) emit(RulesState(rows: rows, error: friendlyError(e)));
    }
  }
}

class AchievementRulesCard extends StatefulWidget {
  const AchievementRulesCard({super.key});
  @override
  State<AchievementRulesCard> createState() => _AchievementRulesCardState();
}

class _AchievementRulesCardState extends State<AchievementRulesCard> {
  String? year;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => AchievementCubit(GetIt.I<SchoolRepository>())..load(),
    child: BlocBuilder<AchievementCubit, RulesState>(
      builder: (context, state) {
        final cubit = context.read<AchievementCubit>();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'شروط الشارات',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text(
                  'اختر شرطًا لكل شارة وفعّله صراحةً. يتم التقييم عند تحديث التنبيهات أو يوميًا على الخادم. الشارات الممنوحة تبقى إنجازًا تاريخيًا مع دليل التقييم.',
                ),
                if (state.busy) const LinearProgressIndicator(),
                for (var i = 0; i < state.rows.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        ReferenceField(
                          collection: 'badges',
                          label: 'الشارة',
                          value: state.rows[i]['badgeId'] as String?,
                          onChanged: state.busy
                              ? (_) {}
                              : (v) => cubit.update(i, 'badgeId', v),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: state.rows[i]['metric'] as String,
                          isExpanded: true,
                          items:
                              const {
                                    'attendance': 'نسبة الحضور',
                                    'examAverage': 'متوسط الاختبارات',
                                    'homework': 'نسبة تسليم الواجبات',
                                    'balance': 'رصيد النقاط',
                                  }.entries
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e.key,
                                      child: Text(e.value),
                                    ),
                                  )
                                  .toList(),
                          onChanged: state.busy
                              ? null
                              : (v) => cubit.update(i, 'metric', v),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 180,
                              child: TextFormField(
                                key: ValueKey(
                                  'threshold-$i-${state.rows[i]['badgeId']}',
                                ),
                                initialValue: '${state.rows[i]['threshold']}',
                                enabled: !state.busy,
                                decoration: const InputDecoration(
                                  labelText: 'الحد الأدنى',
                                ),
                                keyboardType: TextInputType.number,
                                onChanged: (v) => cubit.update(
                                  i,
                                  'threshold',
                                  num.tryParse(v),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 180,
                              child: TextFormField(
                                key: ValueKey(
                                  'minimum-$i-${state.rows[i]['badgeId']}',
                                ),
                                initialValue:
                                    '${state.rows[i]['minimumRecords']}',
                                enabled: !state.busy,
                                decoration: const InputDecoration(
                                  labelText: 'أقل عدد سجلات دراسية',
                                ),
                                keyboardType: TextInputType.number,
                                onChanged: (v) => cubit.update(
                                  i,
                                  'minimumRecords',
                                  int.tryParse(v),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SwitchListTile(
                          title: const Text('تفعيل الشرط'),
                          value: state.rows[i]['enabled'] == true,
                          onChanged: state.busy
                              ? null
                              : (v) => cubit.update(i, 'enabled', v),
                        ),
                        TextButton(
                          onPressed: state.busy ? null : () => cubit.remove(i),
                          child: const Text('إزالة الشرط'),
                        ),
                      ],
                    ),
                  ),
                if (state.error != null) Text(state.error!),
                if (state.saved) const Text('تم حفظ الشروط وإتمام العملية'),
                Wrap(
                  spacing: 12,
                  children: [
                    OutlinedButton(
                      onPressed: state.busy || state.rows.length >= 30
                          ? null
                          : cubit.add,
                      child: const Text('إضافة شرط'),
                    ),
                    FilledButton(
                      onPressed: state.busy ? null : () => cubit.run(),
                      child: const Text('حفظ شروط الشارات'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ReferenceField(
                  collection: 'academicYears',
                  label: 'عام تقييم الشارات',
                  value: year,
                  onChanged: (v) => setState(() => year = v),
                ),
                TextButton(
                  onPressed: state.busy || year == null
                      ? null
                      : () => cubit.run(year: year),
                  child: const Text('حفظ الشروط وتقييم إنجازات العام'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
