import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/domain/catalog.dart';
import '../../../core/domain/points_rules.dart';
import '../../../core/utils/errors.dart';

class RulesState {
  const RulesState({
    this.rows = const [],
    this.busy = false,
    this.error,
    this.saved = false,
  });
  final List<Map<String, dynamic>> rows;
  final bool busy, saved;
  final String? error;
}

class RulesCubit extends Cubit<RulesState> {
  RulesCubit(this.repo) : super(const RulesState());
  final SchoolRepository repo;
  Future<void> load() async {
    emit(const RulesState(busy: true));
    try {
      final saved =
          (await repo.get('settings', 'general'))?.data['pointsRules']
              as List? ??
          [];
      final rows = <Map<String, dynamic>>[];
      for (final mode in ['attendance', 'exam', 'homework']) {
        for (final status
            in mode == 'homework'
                ? submissionLabels.keys
                : attendanceLabels.keys) {
          final match = saved.where(
            (r) => r['mode'] == mode && r['status'] == status,
          );
          rows.add(
            match.isEmpty
                ? {
                    'mode': mode,
                    'status': status,
                    'enabled': false,
                    'amount': 0,
                    'minimumPercentage': 0,
                  }
                : Map<String, dynamic>.from(match.first as Map),
          );
        }
      }
      if (!isClosed) emit(RulesState(rows: rows));
    } catch (e) {
      if (!isClosed) emit(RulesState(error: friendlyError(e)));
    }
  }

  void update(int index, String key, dynamic value) {
    final rows = state.rows.map((r) => Map<String, dynamic>.from(r)).toList();
    rows[index][key] = value;
    emit(RulesState(rows: rows));
  }

  Future<void> save() async {
    final rows = state.rows;
    emit(RulesState(rows: rows, busy: true));
    try {
      await repo.command('savePointsRules', {
        'pointsRules': PointsRules.validate(rows),
      });
      if (!isClosed) emit(RulesState(rows: rows, saved: true));
    } catch (e) {
      if (!isClosed) emit(RulesState(rows: rows, error: friendlyError(e)));
    }
  }
}

class PointsRulesCard extends StatelessWidget {
  const PointsRulesCard({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => RulesCubit(GetIt.I<SchoolRepository>())..load(),
    child: BlocBuilder<RulesCubit, RulesState>(
      builder: (context, state) {
        final cubit = context.read<RulesCubit>();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'قواعد النقاط الآلية',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text(
                  'تُطبق على التسجيلات الجديدة فقط. السجلات السابقة تحتفظ بقواعدها؛ تصحيحها ينشئ معاملة فرق موثقة. القيم السالبة خصومات، ولا تُفعّل أي قاعدة تلقائيًا.',
                ),
                if (state.busy) const LinearProgressIndicator(),
                for (var i = 0; i < state.rows.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${{'attendance': 'الحضور', 'exam': 'الاختبارات', 'homework': 'الواجبات'}[state.rows[i]['mode']]} • ${(state.rows[i]['mode'] == 'homework' ? submissionLabels : attendanceLabels)[state.rows[i]['status']]}',
                          ),
                          value: state.rows[i]['enabled'] == true,
                          onChanged: state.busy
                              ? null
                              : (v) => cubit.update(i, 'enabled', v),
                        ),
                        if (state.rows[i]['enabled'] == true)
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              SizedBox(
                                width: 180,
                                child: TextFormField(
                                  initialValue: '${state.rows[i]['amount']}',
                                  enabled: !state.busy,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        signed: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'النقاط (+ أو −)',
                                  ),
                                  onChanged: (v) => cubit.update(
                                    i,
                                    'amount',
                                    int.tryParse(v),
                                  ),
                                ),
                              ),
                              if (state.rows[i]['mode'] != 'attendance')
                                SizedBox(
                                  width: 180,
                                  child: TextFormField(
                                    initialValue:
                                        '${state.rows[i]['minimumPercentage']}',
                                    enabled: !state.busy,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                      labelText: 'أقل درجة % (٠ بلا شرط)',
                                    ),
                                    onChanged: (v) => cubit.update(
                                      i,
                                      'minimumPercentage',
                                      num.tryParse(v),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                if (state.error != null) Text(state.error!),
                if (state.saved) const Text('تم حفظ قواعد النقاط'),
                FilledButton(
                  onPressed: state.busy || state.rows.isEmpty
                      ? null
                      : cubit.save,
                  child: const Text('حفظ قواعد النقاط'),
                ),
                if (state.rows.isEmpty && !state.busy)
                  TextButton(
                    onPressed: cubit.load,
                    child: const Text('إعادة المحاولة'),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
