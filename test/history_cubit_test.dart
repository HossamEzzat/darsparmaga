import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:darsparmaga/features/activity/presentation/history_cubit.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/core/domain/record.dart';

class Repository extends Mock implements SchoolRepository {}

void main() {
  test('history scans later pages without losing cursor when a filter has no matches', () async {
    final repo = Repository();
    when(
      () => repo.list(
        'activities',
        year: null,
        group: null,
        student: null,
        afterId: null,
        limit: 200,
      ),
    ).thenAnswer(
      (_) async => const RecordPage([
        SchoolRecord(
          id: 'a',
          collection: 'activities',
          data: {'type': 'points', 'createdAt': '2026-11-12T12:00:00Z'},
        ),
      ], true),
    );
    when(
      () => repo.list(
        'activities',
        year: null,
        group: null,
        student: null,
        afterId: 'a',
        limit: 200,
      ),
    ).thenAnswer(
      (_) async => const RecordPage([
        SchoolRecord(
          id: 'b',
          collection: 'activities',
          data: {'type': 'badge', 'createdAt': '2026-11-12T12:00:00Z'},
        ),
      ], false),
    );
    final cubit = HistoryCubit(repo, 'activities')
      ..type = 'badge'
      ..from = '2026-11-12'
      ..to = '2026-11-12';
    await cubit.load();
    expect(cubit.state.records.single.id, 'b');
    expect(cubit.state.hasMore, false);
    await cubit.close();
  });
}
