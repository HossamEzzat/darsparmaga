String? validateField(
  String value, {
  bool required = true,
  String kind = 'text',
}) {
  if (value.trim().isEmpty) return required ? 'هذا الحقل مطلوب' : null;
  if (value.length > 2000) return 'النص أطول من الحد المسموح';
  if (kind == 'number' &&
      (num.tryParse(value) == null ||
          num.parse(value) < 0 ||
          !num.parse(value).isFinite)) {
    return 'أدخل رقمًا موجبًا أو صفرًا';
  }
  if (kind == 'date' && DateTime.tryParse(value) == null) {
    return 'اختر تاريخًا صحيحًا';
  }
  if (kind == 'time' && !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value)) {
    return 'استخدم الصيغة 09:30';
  }
  return null;
}

double? attendanceRate(Iterable<String> statuses) {
  final counted = statuses.where((s) => s != 'excused').toList();
  if (counted.isEmpty) return null;
  return 100 *
      counted.where((s) => s == 'present' || s == 'late').length /
      counted.length;
}

double gradePercentage(num score, num maximum) {
  if (maximum <= 0 || score < 0 || score > maximum) {
    throw ArgumentError('درجة غير صالحة');
  }
  return score / maximum * 100;
}
