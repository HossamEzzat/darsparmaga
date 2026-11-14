import 'package:firebase_core/firebase_core.dart';

String friendlyError(Object error) {
  if (error is FirebaseException) {
    return switch (error.code) {
      'permission-denied' ||
      'unauthenticated' => 'غير مصرح بالدخول. تأكد من حساب المعلم.',
      'unavailable' || 'network-request-failed' =>
        'تعذر الاتصال بالخادم. تحقق من الإنترنت وأعد المحاولة.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'بيانات الدخول غير صحيحة.',
      'too-many-requests' => 'محاولات كثيرة. حاول مرة أخرى لاحقًا.',
      'already-exists' => 'هذا السجل موجود بالفعل.',
      'failed-precondition' ||
      'invalid-argument' ||
      'aborted' => error.message ?? 'تعذر تنفيذ العملية. راجع البيانات.',
      _ => 'تعذر إتمام العملية. أعد المحاولة.',
    };
  }
  if (error is StateError) return error.message;
  return 'حدث خطأ غير متوقع. أعد المحاولة.';
}
