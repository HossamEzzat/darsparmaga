abstract interface class AuthRepository {
  Stream<bool> get changes;
  bool get signedIn;
  bool get configured;
  Future<void> signIn(String email, String password);
  Future<void> signOut();
  Future<void> resetPassword(String email);
}
