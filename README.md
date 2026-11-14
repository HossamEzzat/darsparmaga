# جينيس — إدارة طلاب البرمجة

تطبيق Flutter Web بالعربية فقط، RTL، ومظهر داكن فقط، لم. حسام عزت. الواجهة متجاوبة للموبايل والتابلت والكمبيوتر. Flutter 3.47.2 / Dart 3.13.2.

الموقع: https://dars-59a1a.web.app — يعمل بالسجل المحلي على الجهاز فقط (بدون تخزين سحابي).

## التشغيل

```sh
flutter pub get
flutter run -d chrome --dart-define=LOCAL_PREVIEW=true
```

أو: `./scripts/run-local.sh`

البيانات تُحفظ في متصفح الجهاز. ليست محمية بكلمة مرور سحابية. استخدم التصدير للاحتفاظ بنسخة احتياطية. لا توجد بيانات تجريبية مزروعة.

ابدأ بإنشاء عام دراسي وتعيينه العام الحالي، ثم مجموعة، ثم طلاب وعضويات. أنشئ الحصص والاختبارات والواجبات، وسجّل الحضور والدرجات من «الحضور والتقييم». النقاط والشارات من «إدارة النقاط».

## النشر

```sh
./scripts/deploy-production.sh
```

ينشر واجهة الويب فقط على Firebase Hosting. لا يعتمد التطبيق على Auth أو Firestore أو Cloud Functions.

## الاختبارات

```sh
dart run build_runner build
dart format lib test
flutter analyze
flutter test
flutter build web --dart-define=LOCAL_PREVIEW=true
```

لا تعدّل ملفات Freezed/JSON المولّدة يدويًا. مجلد `functions` اختياري تاريخي وليس جزءًا من تشغيل التطبيق الحالي.

## الحدود

- السجل محلي لكل متصفح/جهاز؛ لا مزامنة بين الأجهزة.
- امسح بيانات الموقع بحذر؛ قد يفقد السجل إن لم تصدّر نسخة.
- التفاصيل في `docs/STATUS.md` و`docs/ARCHITECTURE.md`.
