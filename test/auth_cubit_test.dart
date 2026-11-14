import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';
import 'package:darsparmaga/features/auth/presentation/auth_cubit.dart';

class LocalAuthStub implements AuthRepository {
  final events = StreamController<bool>.broadcast(sync: true);
  @override
  bool get configured => false;
  @override
  bool get signedIn => false;
  @override
  Stream<bool> get changes => events.stream;
  @override
  Future<void> signIn(String email, String password) async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<void> resetPassword(String email) async {}
}

void main() {
  test('enterLocal opens the on-device school record', () async {
    final repo = LocalAuthStub();
    final cubit = AuthCubit(repo);
    cubit.enterLocal();
    expect(cubit.state.signedIn, true);
    expect(cubit.state.preview, true);
    await cubit.logout();
    expect(cubit.state.signedIn, false);
    await cubit.close();
    await repo.events.close();
  });
}
