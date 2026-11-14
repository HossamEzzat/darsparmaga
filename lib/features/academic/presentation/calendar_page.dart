import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/widgets/reference_field.dart';
import '../../../core/utils/errors.dart';

class CalendarState {
  const CalendarState({this.rows = const [], this.busy = false, this.error});
  final List<Map> rows;
  final bool busy;
  final String? error;
}

class CalendarCubit extends Cubit<CalendarState> {
  CalendarCubit(this.repo) : super(const CalendarState());
  final SchoolRepository repo;
  Future<void> load(String year, String date, String? group) async {
    emit(const CalendarState(busy: true));
    try {
      final result = await repo.query('calendarSessions', {
        'year': year,
        'date': date,
        'group': group,
      });
      if (!isClosed) {
        emit(CalendarState(rows: (result['rows'] as List).cast<Map>()));
      }
    } catch (e) {
      if (!isClosed) emit(CalendarState(error: friendlyError(e)));
    }
  }
}

class SessionCalendar extends StatelessWidget {
  const SessionCalendar({super.key});
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CalendarCubit(GetIt.I<SchoolRepository>()),
    child: const _CalendarBody(),
  );
}

class _CalendarBody extends StatefulWidget {
  const _CalendarBody();
  @override
  State<_CalendarBody> createState() => _CalendarBodyState();
}

class _CalendarBodyState extends State<_CalendarBody> {
  String? year, group;
  DateTime selected = DateTime.now();
  void load() {
    if (year != null) {
      context.read<CalendarCubit>().load(
        year!,
        selected.toIso8601String().substring(0, 10),
        group,
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CalendarCubit, CalendarState>(
        builder: (context, state) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'تقويم الحصص',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: 260,
                  child: ReferenceField(
                    collection: 'academicYears',
                    label: 'العام الدراسي',
                    value: year,
                    onChanged: (v) {
                      setState(() {
                        year = v;
                        group = null;
                      });
                      load();
                    },
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: ReferenceField(
                    collection: 'groups',
                    label: 'المجموعة (اختياري)',
                    required: false,
                    value: group,
                    year: year,
                    onChanged: (v) {
                      setState(() => group = v);
                      load();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: CalendarDatePicker(
                initialDate: selected,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
                onDateChanged: (v) {
                  selected = v;
                  load();
                },
              ),
            ),
            const SizedBox(height: 20),
            if (state.busy) const LinearProgressIndicator(),
            if (state.error != null) Text(state.error!),
            if (!state.busy && state.rows.isEmpty)
              const Text('لا توجد حصص لعرضها. اختر العام والتاريخ.'),
            for (final row in state.rows)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.event),
                  title: Text(row['title']),
                  subtitle: Text('${row['startTime']} — ${row['endTime']}'),
                ),
              ),
          ],
        ),
      );
}
