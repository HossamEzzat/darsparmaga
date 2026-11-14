import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/auth_repository.dart';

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

  void enterLocal() {
    emit(const AuthState(signedIn: true, preview: true));
  }

  Future<void> logout() async {
    await repository.signOut();
    emit(const AuthState());
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
