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
  Future<void> Function() action, {
  String success = 'تم الحفظ بنجاح',
}) async {
  final cubit = context.read<ActionCubit>();
  final error = await cubit.run(action);
  if (context.mounted) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(error ?? success),
        backgroundColor: error == null
            ? const Color(0xFF14532D)
            : const Color(0xFF7F1D1D),
      ),
    );
  }
  return error == null;
}

Future<bool> confirm(
  BuildContext context,
  String message, {
  String confirmLabel = 'تأكيد',
  bool destructive = false,
}) async =>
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
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(c).colorScheme.error,
                    foregroundColor: Colors.white,
                  )
                : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;
