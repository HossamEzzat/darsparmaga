import 'package:firebase_auth/firebase_auth.dart';

import '../domain/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this.auth, this.ownerUid);
  final FirebaseAuth auth;
  final String ownerUid;
  @override
  bool get configured => true;
  @override
  bool get signedIn => auth.currentUser?.uid == ownerUid;
  @override
  Stream<bool> get changes =>
      auth.authStateChanges().map((u) => u?.uid == ownerUid);
  @override
  Future<void> signIn(String email, String password) async {
    if (ownerUid.isEmpty) {
      throw StateError(
        'الدخول السحابي لم يُفعّل لحساب المعلم بعد. يمكنك استخدام السجل المحلي مؤقتًا.',
      );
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

class PreviewAuthRepository implements AuthRepository {
  @override
  bool get configured => false;
  @override
  bool get signedIn => false;
  @override
  Stream<bool> get changes => Stream.value(false);
  @override
  Future<void> signIn(String email, String password) async =>
      throw StateError('لم يتم إعداد الاتصال السحابي بعد.');
  @override
  Future<void> signOut() async {}
  @override
  Future<void> resetPassword(String email) async =>
      throw StateError('لم يتم إعداد الاتصال السحابي بعد.');
}
