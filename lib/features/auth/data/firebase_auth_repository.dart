import 'package:firebase_auth/firebase_auth.dart';

import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this.auth, this.ownerUid);
  final FirebaseAuth auth;
  final String ownerUid;

  @override
  bool get configured => ownerUid.isNotEmpty;

  @override
  bool get signedIn => auth.currentUser?.uid == ownerUid;

  @override
  Stream<bool> get changes =>
      auth.authStateChanges().map((u) => u?.uid == ownerUid);

  @override
  Future<void> signIn(String email, String password) async {
    if (ownerUid.isEmpty) {
      throw StateError('لم يُضبط حساب المعلم في إعدادات التطبيق.');
    }
    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (credential.user?.uid != ownerUid) {
      await auth.signOut();
      throw StateError('هذا الحساب غير مصرح له بالدخول.');
    }
  }

  @override
  Future<void> signOut() => auth.signOut();

  @override
  Future<void> resetPassword(String email) =>
      auth.sendPasswordResetEmail(email: email.trim());
}
