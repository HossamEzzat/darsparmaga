import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../utils/errors.dart';

class ActionCubit extends Cubit<bool> {
  ActionCubit() : super(false);
  Future<String?> run(Future<void> Function() action) async {
    if (state) return 'انتظر اكتمال العملية الحالية';
    emit(true);
    try {
      await action();
      return null;
    } catch (e) {
      return friendlyError(e);
    } finally {
      if (!isClosed) emit(false);
    }
  }
}

Future<bool> perform(
  BuildContext context,
  Future<void> Function() action,
) async {
  final cubit = context.read<ActionCubit>();
  final error = await cubit.run(action);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? 'تم الحفظ بنجاح')));
  }
  return error == null;
}

Future<bool> confirm(BuildContext context, String message) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد العملية'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    ) ??
    false;
