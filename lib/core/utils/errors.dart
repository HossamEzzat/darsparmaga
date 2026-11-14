String friendlyError(Object error) {
  if (error is StateError) return error.message;
  return 'حدث خطأ غير متوقع. أعد المحاولة.';
}
