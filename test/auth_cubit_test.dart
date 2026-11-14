import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:darsparmaga/features/auth/domain/auth_repository.dart';
import 'package:darsparmaga/features/auth/presentation/auth_cubit.dart';

class DelayedAuth implements AuthRepository {
  final events = StreamController<bool>.broadcast(sync: true);
  final complete = Completer<void>();
  bool authenticated = false;
  @override
  bool get configured => true;
  @override
  bool get signedIn => authenticated;
  @override
  Stream<bool> get changes => events.stream;
  @override
  Future<void> signIn(String email, String password) async {
    authenticated = true;
    events.add(true);
    await complete.future;
  }

  @override
  Future<void> signOut() async {
    authenticated = false;
    events.add(false);
  }

  @override
  Future<void> resetPassword(String email) async {}
}

void main() {
  test('auth does not expose a signed-in route before repository switching finishes', () async {
    final repo = DelayedAuth();
    final cubit = AuthCubit(repo);
    final future = cubit.login('test@example.com', 'test');
    expect(cubit.state.busy, true);
    expect(cubit.state.signedIn, false);
    repo.complete.complete();
    await future;
    expect(cubit.state.signedIn, true);
    expect(cubit.state.busy, false);
    await cubit.close();
    await repo.events.close();
  });
}
