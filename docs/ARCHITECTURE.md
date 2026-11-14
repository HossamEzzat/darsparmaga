# المعمارية والبيانات

## تدفق العمل

Flutter Material 3 / RTL / Cairo → Cubit → SchoolRepository → Cloud Firestore للقراءة وCloud Functions للكتابة. get_it يوفّر الاعتماديات؛ GoRouter يحمي المسارات. نماذج السجلات Freezed/JSON، والنماذج العامة مشتركة لتقليل التكرار. الوحدات المتخصصة للحضور والنقاط والتقارير منفصلة. المحرك المحلي SchoolEngine ينفّذ وضع الجهاز فقط ولا يُستخدم لحساب الرصيد السحابي.

## مجموعات Firestore

| المجموعة | الحقول والعلاقات الأساسية |
|---|---|
| students | name، code الفريد، phone/guardianPhone اختياريان، enrollmentDate، notes، status |
| academicYears | name، startDate، endDate، status |
| terms | academicYearId، name، startDate، endDate؛ لا يُقبل تاريخ خارج العام |
| groups | academicYearId، name، schedule، description، status |
| enrollments | studentId + academicYearId + groupId؛ معرّف حتمي يسمح بأكثر من مجموعة للطالب |
| sessions | year/group، termId اختياري، title، date، startTime/endTime، description، status |
| exams / homework | year/group، termId اختياري، title، date أو dueDate، maxScore، description، status |
| attendanceRecords | sourceId + studentId، year/group، status، notes، date |
| examResults / homeworkSubmissions | نفس العلاقات + score/maxScore؛ حضور الاختبار محفوظ مع نتيجته |
| pointTransactions | student/year، amount الموقّع، reason، sourceType، sourceId، createdBy، reversalReference، fingerprint |
| pointBalances | طالب/عام؛ balance، earned، deducted، updatedAt |
| badges / studentBadges | تعريف الشارة وشروطها؛ طالب/عام/شارة وتاريخ المنح |
| rewards / rewardRedemptions | اسم وتكلفة صحيحة موجبة؛ طالب/عام/مكافأة ومعاملة الصرف |
| activities | نوع الحدث، actor، الكيان، الطالب/العام/المجموعة عند توفرها، before/after، createdAt |
| notifications | category، description، read، student/year، createdAt |
| settings/general | currentYearId، allowNegative، attendanceThreshold |
| studentCodes / reversals | فهارس تفرد الخادم ومنع تكرار العكس |
| private/owner | uid المسموح الوحيد؛ لا يسمح للعميل بقراءته أو كتابته |

المعرفات Strings، التواريخ الدراسية YYYY-MM-DD، أوقات الحصص HH:mm، الطوابع الزمنية ISO-8601 UTC، الدرجات أرقام، النقاط أعداد صحيحة. التقارير تستخدم تاريخ القاهرة مع التوقيت الصيفي.

## الحماية والاتساق

- الرفض الافتراضي لكل الكتابات المباشرة؛ قراءة المجموعات المعروفة للمعلم وحده.
- الدوال تتحقق من OWNER_UID، الحقول، العلاقات، حالة العام والمجموعة، وتفرد كود الطالب.
- النقاط والصرف والعكس معاملات Firestore ذرّية. requestId يمنع تكرار الطلب؛ يمنع إعادة استخدامه بمحتوى مختلف، ويمنع عكس العملية مرتين.
- الصرف لا يسمح برصيد غير كافٍ حتى عند السماح برصيد سالب للتعديل اليدوي.
- السجلات المهمة لا تُعدل مباشرة. تصحيح النقاط بمعاملة عكسية. التعديل الدراسي يسجل القيم السابقة واللاحقة.
- updatedAt يرفض الحفظ فوق تعديل أحدث؛ قوائم النشاط تُقرأ زمنيًا وبصفحات.
- مجموعات النقاط والعضوية مرتبطة بالعام، ولا تُنقل السجلات التاريخية بين الأعوام والمجموعات.
- CSV يحمي الخلايا التي قد تُفسر كصيغ. الملفات الاحتياطية تحتوي بيانات خاصة وليست للنشر العام.

## الاستعلامات والاحتفاظ

القوائم 50 سجلًا في الصفحة، والمراجع تُحمّل صفحات عند الطلب؛ البحث العام يبدأ بالاسم أو الكود، حتى 20 نتيجة لكل بحث. الفهارس المركبة في firestore.indexes.json. لا حذف تلقائي للطلاب؛ الأرشفة تحفظ التاريخ. لا توجد سياسة محو أو TTL مفروضة.

التقارير والاستعادة تضع حدودًا صريحة: 5000 سجل لكل مجموعة مستعلم عنها، 200 طالب للتسجيل الجماعي، 100 طالب في دفعة CSV، 400 سجل للاستعادة إلى قاعدة فارغة فقط. النسخ الأكبر تحتاج مسار استعادة إداري قبل الاستخدام واسع النطاق. لا تُستبدل بيانات سحابية أحدث بنسخة محلية.

Firestore cache هو خيار القراءة دون اتصال للأجهزة الموثوقة. LocalStorage في وضع الجهاز منفصل، وليس طبقة مزامنة أو المصدر الموثوق للسحابة. Hive CE لم يُضف لتجنب تكرار التخزين دون حاجة واضحة.
