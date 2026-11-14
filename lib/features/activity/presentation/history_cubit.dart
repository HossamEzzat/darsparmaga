import '../../../core/domain/record.dart';
import '../../../core/domain/school_engine.dart';
import '../../../core/utils/errors.dart';
import '../../records/presentation/records_cubit.dart';

class HistoryCubit extends RecordsCubit {
  HistoryCubit(super.repo, super.collection);
  String? type, from, to;
  String? _cursor;
  int _generation = 0;
  bool matches(SchoolRecord row) {
    if (type != null &&
        row.text(
              collection == 'notifications'
                  ? 'category'
                  : collection == 'activities'
                  ? 'type'
                  : collection == 'pointTransactions'
                  ? 'sourceType'
                  : 'status',
            ) !=
            type) {
      return false;
    }
    final timestamp = DateTime.tryParse(row.text('createdAt'));
    final date = row.text('date').isNotEmpty
        ? row.text('date')
        : timestamp == null
        ? ''
        : cairoToday(timestamp);
    return (from == null || date.compareTo(from!) >= 0) &&
        (to == null || date.compareTo(to!) <= 0);
  }

  @override
  Future<void> load({bool more = false}) async {
    if (more && state.loading) return;
    final generation = ++_generation;
    if (!more) _cursor = null;
    final old = more ? state.records : <SchoolRecord>[];
    emit(RecordsState(records: old, loading: true));
    try {
      var cursor = _cursor;
      var hasMore = false;
      final found = <SchoolRecord>[];
      // Bound reads per action. If a sparse filter finds nothing, the user can continue scanning.
      for (var scan = 0; scan < 3; scan++) {
        final page = await repository.list(
          collection,
          year: year,
          group: group,
          student: student,
          afterId: cursor,
          limit: 200,
        );
        if (generation != _generation || isClosed) return;
        found.addAll(page.records.where(matches));
        hasMore = page.hasMore;
        if (page.records.isNotEmpty) cursor = page.records.last.id;
        if (!hasMore || found.isNotEmpty) break;
        if (page.records.isEmpty) throw StateError('تعذر متابعة تحميل السجل');
      }
      _cursor = cursor;
      if (!isClosed) {
        emit(RecordsState(records: [...old, ...found], hasMore: hasMore));
      }
    } catch (e) {
      if (!isClosed && generation == _generation) {
        emit(
          RecordsState(records: old, error: friendlyError(e), hasMore: more),
        );
      }
    }
  }
}
