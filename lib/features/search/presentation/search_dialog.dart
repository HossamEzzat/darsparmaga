import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/school_repository.dart';
import '../../../core/utils/errors.dart';

class SearchState {
  const SearchState({this.rows = const [], this.busy = false, this.error});
  final List<Map<String, dynamic>> rows;
  final bool busy;
  final String? error;
}

class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this.repository) : super(const SearchState());
  final SchoolRepository repository;
  Future<void> search(String query) async {
    if (query.trim().length < 2) {
      emit(const SearchState(error: 'اكتب حرفين على الأقل'));
      return;
    }
    emit(const SearchState(busy: true));
    try {
      final data = await repository.query('searchRecords', {'query': query});
      if (!isClosed) {
        emit(
          SearchState(
            rows: (data['results'] as List)
                .map((r) => Map<String, dynamic>.from(r as Map))
                .toList(),
          ),
        );
      }
    } catch (e) {
      if (!isClosed) emit(SearchState(error: friendlyError(e)));
    }
  }
}

class SearchDialog extends StatefulWidget {
  const SearchDialog({super.key});
  @override
  State<SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends State<SearchDialog> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => SearchCubit(GetIt.I<SchoolRepository>()),
    child: BlocBuilder<SearchCubit, SearchState>(
      builder: (context, state) => AlertDialog(
        title: const Text('البحث العام'),
        content: SizedBox(
          width: 540,
          height: 420,
          child: Column(
            children: [
              TextField(
                controller: input,
                autofocus: true,
                onSubmitted: context.read<SearchCubit>().search,
                decoration: InputDecoration(
                  labelText: 'بداية اسم الطالب أو الكود أو المجموعة',
                  suffixIcon: IconButton(
                    tooltip: 'بحث',
                    onPressed: state.busy
                        ? null
                        : () => context.read<SearchCubit>().search(input.text),
                    icon: const Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (state.busy) const LinearProgressIndicator(),
              if (state.error != null) Text(state.error!),
              Expanded(
                child: ListView(
                  children: [
                    for (final row in state.rows)
                      ListTile(
                        title: Text(row['name']),
                        subtitle: Text(row['code']),
                        leading: Icon(
                          row['collection'] == 'students'
                              ? Icons.person_outline
                              : Icons.group_outlined,
                        ),
                        onTap: () {
                          final path = row['collection'] == 'students'
                              ? '/students/${row['id']}'
                              : '/groups';
                          Navigator.pop(context);
                          context.go(path);
                        },
                      ),
                    if (!state.busy && state.rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('لا توجد نتائج لعرضها.'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    ),
  );
}
