import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../core/di/school_session.dart';
import '../domain/auth_repository.dart';
import '../../../core/utils/errors.dart';

class AuthState {
  const AuthState({
    this.signedIn = false,
    this.busy = false,
    this.preview = false,
    this.message,
  });
  final bool signedIn, busy, preview;
  final String? message;
}

class AuthCubit extends Cubit<AuthState> {
  AuthCubit(this.repository) : super(AuthState(signedIn: repository.signedIn)) {
    _subscription = repository.changes.listen((value) {
      if (!isClosed && !state.preview && !state.busy) {
        emit(AuthState(signedIn: value));
      }
    });
  }
  final AuthRepository repository;
  late final StreamSubscription<bool> _subscription;
  Future<void> login(String email, String password) async {
    emit(const AuthState(busy: true));
    try {
      await repository.signIn(email, password);
      if (GetIt.I.isRegistered<SchoolSession>()) {
        GetIt.I<SchoolSession>().useCloud();
      }
      emit(AuthState(signedIn: repository.signedIn));
    } catch (e) {
      emit(AuthState(message: friendlyError(e)));
    }
  }

  void preview() {
    if (GetIt.I.isRegistered<SchoolSession>()) {
      GetIt.I<SchoolSession>().useLocal();
      emit(const AuthState(signedIn: true, preview: true));
      return;
    }
    if (!repository.configured) {
      emit(const AuthState(signedIn: true, preview: true));
    }
  }

  Future<void> logout() async {
    await repository.signOut();
    emit(const AuthState());
  }

  Future<void> reset(String email) async {
    emit(const AuthState(busy: true));
    try {
      await repository.resetPassword(email);
      emit(
        const AuthState(
          message: 'إذا كان البريد مسجلًا ستصلك رسالة استعادة كلمة المرور.',
        ),
      );
    } catch (e) {
      emit(AuthState(message: friendlyError(e)));
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
