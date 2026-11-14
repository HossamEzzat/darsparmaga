import '../domain/auth_repository.dart';

/// Device-only session. No cloud sign-in.
class LocalAuthRepository implements AuthRepository {
  @override
  bool get configured => false;
  @override
  bool get signedIn => false;
  @override
  Stream<bool> get changes => Stream.value(false);
  @override
  Future<void> signIn(String email, String password) async =>
      throw StateError('التطبيق يعمل بالسجل المحلي فقط.');
  @override
  Future<void> signOut() async {}
  @override
  Future<void> resetPassword(String email) async =>
      throw StateError('التطبيق يعمل بالسجل المحلي فقط.');
}
