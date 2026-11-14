import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:darsparmaga/core/domain/school_repository.dart';
import 'package:darsparmaga/core/domain/record.dart';
import 'package:darsparmaga/features/records/presentation/records_cubit.dart';

class MockRepository extends Mock implements SchoolRepository {}

void main() {
  test('export includes later pages and applies filters without mutating displayed records', () async {
    final repo = MockRepository();
    when(
      () => repo.list(
        'students',
        year: 'year',
        group: null,
        student: null,
        afterId: null,
        limit: 200,
      ),
    ).thenAnswer(
      (_) async => const RecordPage([
        SchoolRecord(
          id: 'a',
          collection: 'students',
          data: {'name': 'عمر', 'status': 'archived'},
        ),
      ], true),
    );
    when(
      () => repo.list(
        'students',
        year: 'year',
        group: null,
        student: null,
        afterId: 'a',
        limit: 200,
      ),
    ).thenAnswer(
      (_) async => const RecordPage([
        SchoolRecord(
          id: 'b',
          collection: 'students',
          data: {'name': 'علي', 'status': 'active'},
        ),
      ], false),
    );
    final cubit = RecordsCubit(repo, 'students')..year = 'year';
    final exported = await cubit.exportRecords(query: 'ع', status: 'active');
    expect(exported.map((r) => r.id), ['b']);
    expect(cubit.state.records, isEmpty);
    await cubit.close();
  });

  late MockRepository repo;
  setUp(() {
    repo = MockRepository();
  });
  blocTest<RecordsCubit, RecordsState>(
    'load emits loading then data',
    build: () {
      when(
        () => repo.list(
          'students',
          year: null,
          group: null,
          student: null,
          afterId: null,
        ),
      ).thenAnswer(
        (_) async => const RecordPage([
          SchoolRecord(id: '1', collection: 'students'),
        ], false),
      );
      return RecordsCubit(repo, 'students');
    },
    act: (c) => c.load(),
    expect: () => [
      isA<RecordsState>().having((s) => s.loading, 'loading', true),
      isA<RecordsState>()
          .having((s) => s.records.length, 'length', 1)
          .having((s) => s.loading, 'loading', false),
    ],
  );
  blocTest<RecordsCubit, RecordsState>(
    'failure is visible and stops loading',
    build: () {
      when(
        () => repo.list(
          'students',
          year: null,
          group: null,
          student: null,
          afterId: null,
        ),
      ).thenThrow(StateError('تعذر التحميل'));
      return RecordsCubit(repo, 'students');
    },
    act: (c) => c.load(),
    expect: () => [
      isA<RecordsState>().having((s) => s.loading, 'loading', true),
      isA<RecordsState>()
          .having((s) => s.error, 'error', 'تعذر التحميل')
          .having((s) => s.loading, 'loading', false),
    ],
  );
}
