import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';

class ReportState {
  const ReportState({this.data, this.busy = false, this.error});
  final Map<String, dynamic>? data;
  final bool busy;
  final String? error;
}

class ReportCubit extends Cubit<ReportState> {
  ReportCubit(this.repository) : super(const ReportState());
  final SchoolRepository repository;
  Future<void> generate(
    String year,
    String from,
    String to, {
    String? group,
  }) async {
    emit(const ReportState(busy: true));
    try {
      final data = await repository.report(year, from, to, group: group);
      if (!isClosed) emit(ReportState(data: data));
    } catch (e) {
      if (!isClosed) emit(ReportState(error: friendlyError(e)));
    }
  }
}
