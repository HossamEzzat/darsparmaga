import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/domain/record.dart';
import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';

class RecordsState {
  const RecordsState({
    this.records = const [],
    this.loading = false,
    this.hasMore = false,
    this.error,
  });
  final List<SchoolRecord> records;
  final bool loading, hasMore;
  final String? error;
}

class RecordsCubit extends Cubit<RecordsState> {
  RecordsCubit(this.repository, this.collection) : super(const RecordsState());
  final SchoolRepository repository;
  final String collection;
  String? year, group, student;
  Future<void> load({bool more = false}) async {
    if (state.loading) return;
    final old = more ? state.records : <SchoolRecord>[];
    emit(RecordsState(records: old, loading: true));
    try {
      final page = await repository.list(
        collection,
        year: year,
        group: group,
        student: student,
        afterId: more && old.isNotEmpty ? old.last.id : null,
      );
      if (!isClosed) {
        emit(
          RecordsState(
            records: [...old, ...page.records],
            hasMore: page.hasMore,
          ),
        );
      }
    } catch (e) {
      if (!isClosed) emit(RecordsState(records: old, error: friendlyError(e)));
    }
  }

  Future<bool> save(String? id, Map<String, dynamic> data) async {
    try {
      await repository.save(collection, id, data);
      await load();
      return true;
    } catch (e) {
      emit(
        RecordsState(
          records: state.records,
          hasMore: state.hasMore,
          error: friendlyError(e),
        ),
      );
      return false;
    }
  }

  Future<List<SchoolRecord>> exportRecords({
    String query = '',
    String status = 'all',
    bool descending = false,
  }) async {
    final selectedYear = year, selectedGroup = group, selectedStudent = student;
    final rows = <SchoolRecord>[];
    String? cursor;
    do {
      final page = await repository.list(
        collection,
        year: selectedYear,
        group: selectedGroup,
        student: selectedStudent,
        afterId: cursor,
        limit: 200,
      );
      rows.addAll(page.records);
      if (rows.length > 10000) {
        throw StateError(
          'القائمة أكبر من حد التصدير المباشر. ضيّق التصفية ثم أعد التصدير.',
        );
      }
      if (!page.hasMore) break;
      if (page.records.isEmpty || page.records.last.id == cursor) {
        throw StateError('تعذر إكمال التصدير. أعد المحاولة.');
      }
      cursor = page.records.last.id;
    } while (true);
    final filtered = rows
        .where(
          (r) =>
              (status == 'all' || (status == 'archived') == r.archived) &&
              (r.title.contains(query) || r.text('code').contains(query)),
        )
        .toList();
    filtered.sort(
      (a, b) =>
          descending ? b.title.compareTo(a.title) : a.title.compareTo(b.title),
    );
    return filtered;
  }
}
