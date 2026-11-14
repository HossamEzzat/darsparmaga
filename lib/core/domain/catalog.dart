class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.required = true,
    this.kind = 'text',
    this.source,
    this.options = const {},
  });
  final String key, label, kind;
  final bool required;
  final String? source;
  final Map<String, String> options;
}

class ModuleSpec {
  const ModuleSpec(this.collection, this.label, this.singular, this.fields);
  final String collection, label, singular;
  final List<FieldSpec> fields;
}

const yearField = FieldSpec(
  'academicYearId',
  'العام الدراسي',
  kind: 'reference',
  source: 'academicYears',
);
const groupField = FieldSpec(
  'groupId',
  'المجموعة',
  kind: 'reference',
  source: 'groups',
);
const termField = FieldSpec(
  'termId',
  'الفصل الدراسي (اختياري)',
  required: false,
  kind: 'reference',
  source: 'terms',
);
const modules = <ModuleSpec>[
  ModuleSpec('terms', 'الفصول الدراسية', 'فصل دراسي', [
    FieldSpec('name', 'اسم الفصل'),
    yearField,
    FieldSpec('startDate', 'بداية الفصل', kind: 'date'),
    FieldSpec('endDate', 'نهاية الفصل', kind: 'date'),
  ]),
  ModuleSpec('students', 'الطلاب', 'طالب', [
    FieldSpec('name', 'اسم الطالب'),
    FieldSpec('code', 'كود الطالب'),
    FieldSpec('phone', 'رقم الهاتف', required: false),
    FieldSpec('guardianPhone', 'هاتف ولي الأمر', required: false),
    FieldSpec('enrollmentDate', 'تاريخ الالتحاق', kind: 'date'),
    FieldSpec('notes', 'ملاحظات', required: false),
  ]),
  ModuleSpec('groups', 'المجموعات', 'مجموعة', [
    FieldSpec('name', 'اسم المجموعة'),
    yearField,
    FieldSpec('schedule', 'مواعيد الحصص'),
    FieldSpec('description', 'الوصف', required: false),
  ]),
  ModuleSpec('academicYears', 'الأعوام الدراسية', 'عام دراسي', [
    FieldSpec('name', 'اسم العام الدراسي'),
    FieldSpec('startDate', 'بداية العام', kind: 'date'),
    FieldSpec('endDate', 'نهاية العام', kind: 'date'),
  ]),
  ModuleSpec('enrollments', 'عضوية المجموعات', 'عضوية', [
    FieldSpec('studentId', 'الطالب', kind: 'reference', source: 'students'),
    yearField,
    groupField,
  ]),
  ModuleSpec('sessions', 'الحصص والدروس', 'حصة', [
    FieldSpec('title', 'عنوان الدرس'),
    yearField,
    groupField,
    termField,
    FieldSpec('date', 'التاريخ', kind: 'date'),
    FieldSpec('startTime', 'وقت البداية', kind: 'time'),
    FieldSpec('endTime', 'وقت النهاية', kind: 'time'),
    FieldSpec('description', 'وصف الدرس', required: false),
  ]),
  ModuleSpec('exams', 'الاختبارات', 'اختبار', [
    FieldSpec('title', 'عنوان الاختبار'),
    yearField,
    groupField,
    termField,
    FieldSpec('date', 'التاريخ', kind: 'date'),
    FieldSpec('maxScore', 'الدرجة النهائية', kind: 'number'),
    FieldSpec('description', 'الوصف', required: false),
  ]),
  ModuleSpec('homework', 'الواجبات', 'واجب', [
    FieldSpec('title', 'عنوان الواجب'),
    yearField,
    groupField,
    termField,
    FieldSpec('dueDate', 'موعد التسليم', kind: 'date'),
    FieldSpec('maxScore', 'الدرجة النهائية', kind: 'number'),
    FieldSpec('description', 'التعليمات', required: false),
  ]),
  ModuleSpec('badges', 'الشارات', 'شارة', [
    FieldSpec('name', 'اسم الشارة'),
    FieldSpec('criteria', 'شروط الاستحقاق'),
    FieldSpec('description', 'الوصف', required: false),
  ]),
  ModuleSpec('rewards', 'المكافآت', 'مكافأة', [
    FieldSpec('name', 'اسم المكافأة'),
    FieldSpec('cost', 'تكلفة النقاط', kind: 'number'),
    FieldSpec('description', 'الوصف', required: false),
  ]),
];
ModuleSpec moduleFor(String collection) =>
    modules.firstWhere((m) => m.collection == collection);
const attendanceLabels = {
  'present': 'حاضر',
  'absent': 'غائب',
  'late': 'متأخر',
  'excused': 'بعذر',
};
const submissionLabels = {
  'submitted': 'تم التسليم',
  'missing': 'لم يسلم',
  'late': 'متأخر',
  'excused': 'بعذر',
};
