import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/domain/record.dart';
import '../../../core/utils/errors.dart';

class WorkflowState {
  const WorkflowState({
    this.students = const [],
    this.records = const {},
    this.busy = false,
    this.error,
  });
  final List<SchoolRecord> students;
  final Map<String, Map<String, dynamic>> records;
  final bool busy;
  final String? error;
}

class WorkflowCubit extends Cubit<WorkflowState> {
  WorkflowCubit(this.repository) : super(const WorkflowState());
  final SchoolRepository repository;
  SchoolRecord? target;
  String mode = 'attendance';
  bool dirty = false;
  void reset() {
    dirty = false;
    target = null;
    emit(const WorkflowState());
  }

  Future<void> load(SchoolRecord entity, String value) async {
    dirty = false;
    target = entity;
    mode = value;
    emit(const WorkflowState(busy: true));
    try {
      final enrollment = await repository.list(
        'enrollments',
        year: entity.text('academicYearId'),
        group: entity.text('groupId'),
        limit: 200,
      );
      if (enrollment.hasMore) {
        throw StateError(
          'المجموعة أكبر من ٢٠٠ طالب. قسّمها قبل التسجيل الجماعي.',
        );
      }
      final ids = enrollment.records
          .where((e) => !e.archived)
          .map((e) => e.text('studentId'))
          .toSet();
      final students = (await Future.wait(
        ids.map((id) => repository.get('students', id)),
      )).whereType<SchoolRecord>().where((s) => !s.archived).toList();
      String? after;
      final collection = value == 'attendance'
          ? 'attendanceRecords'
          : value == 'exam'
          ? 'examResults'
          : 'homeworkSubmissions';
      final saved = <SchoolRecord>[];
      after = null;
      do {
        final page = await repository.list(
          collection,
          year: entity.text('academicYearId'),
          group: entity.text('groupId'),
          afterId: after,
          limit: 200,
        );
        saved.addAll(
          page.records.where((r) => r.text('sourceId') == entity.id),
        );
        if (!page.hasMore) break;
        after = page.records.last.id;
      } while (true);
      if (!isClosed) {
        emit(
          WorkflowState(
            students: students,
            records: {
              for (final student in students)
                student.id: {
                  'status': value == 'homework' ? 'missing' : 'present',
                },
              for (final r in saved) r.text('studentId'): r.data,
            },
          ),
        );
      }
    } catch (e) {
      if (!isClosed) emit(WorkflowState(error: friendlyError(e)));
    }
  }

  void update(String id, String key, dynamic value) {
    dirty = true;
    emit(
      WorkflowState(
        students: state.students,
        records: {
          ...state.records,
          id: {...?state.records[id], key: value},
        },
      ),
    );
  }

  void markAll() {
    dirty = true;
    emit(
      WorkflowState(
        students: state.students,
        records: {
          for (final student in state.students)
            student.id: {
              ...?state.records[student.id],
              'status': mode == 'homework' ? 'submitted' : 'present',
            },
        },
      ),
    );
  }

  Future<void> save() async {
    if (target == null || state.students.isEmpty) {
      throw StateError('اختر سجلًا يحتوي على طلاب أولًا.');
    }
    final rows = state.students
        .map((s) => {'studentId': s.id, ...?state.records[s.id]})
        .toList();
    if (rows.any((r) => r['status'] == null)) {
      throw StateError('حدد حالة كل طالب قبل الحفظ.');
    }
    try {
      for (var start = 0; start < rows.length; start += 100) {
        await repository.command('saveAcademicRecords', {
          'mode': mode,
          'sourceCollection': target!.collection,
          'sourceId': target!.id,
          'rows': rows.skip(start).take(100).toList(),
        });
      }
    } catch (_) {
      // Reload committed chunks so retrying cannot duplicate points or use stale versions.
      await load(target!, mode);
      rethrow;
    }
    await load(target!, mode);
  }
}
