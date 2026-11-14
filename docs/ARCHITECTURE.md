# المعمارية والبيانات

## تدفق العمل

Flutter Material 3 / RTL / Cairo → Cubit → SchoolRepository → SchoolEngine على الجهاز مع حفظ SharedPreferences. get_it يوفّر الاعتماديات؛ GoRouter يحمي المسارات. نماذج السجلات Freezed/JSON. الوحدات المتخصصة للحضور والنقاط والتقارير منفصلة.

## التخزين

- المصدر الوحيد للبيانات أثناء التشغيل: `PreviewRepository` + `SchoolEngine`.
- لا Firebase Auth ولا Firestore ولا Cloud Functions في مسار التطبيق الحالي.
- النسخ الاحتياطية عبر التصدير/الاستيراد من الواجهة.

## مجموعات البيانات (محليًا)

| المجموعة | الحقول والعلاقات الأساسية |
|---|---|
| students | name، code الفريد، phone/guardianPhone اختياريان، enrollmentDate، notes، status |
| academicYears | name، startDate، endDate، status |
| terms | academicYearId، name، startDate، endDate |
| groups | academicYearId، name، schedule، description، status |
| enrollments | studentId + academicYearId + groupId |
| sessions / exams / homework | year/group مع التواريخ والدرجات |
| attendanceRecords / examResults / homeworkSubmissions | السجلات الدراسية |
| pointTransactions / pointBalances | دفتر النقاط والأرصدة |
| badges / studentBadges / rewards / rewardRedemptions | الشارات والمكافآت |
| activities / notifications / settings | السجل والتنبيهات والإعدادات |

## الاتساق

- النقاط والصرف والعكس عبر المحرك مع requestId لمنع التكرار.
- السجلات المهمة لا تُعدَّل مباشرة؛ التصحيحات تُضاف إلى الدفتر.
- التقارير والاستعادة تضع حدودًا صريحة كما في الواجهة.
