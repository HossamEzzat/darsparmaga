# جينيس — إدارة طلاب البرمجة

تطبيق Flutter Web بالعربية فقط، RTL، ومظهر داكن فقط، لم. حسام عزت. واجهة متجاوبة للموبايل والتابلت والكمبيوتر. Flutter 3.47.2 / Dart 3.13.2.

الموقع المنشور: https://dars-59a1a.web.app — الواجهة والحساب جاهزان، والحفظ السحابي ينتظر تفعيل Blaze ونشر الدوال. تفاصيل الحالة الفعلية في docs/STATUS.md.

## التشغيل الآن

```sh
flutter pub get
flutter run -d chrome --dart-define=LOCAL_PREVIEW=true
```

الوضع المحلي يحفظ البيانات في متصفح الجهاز، منفصلًا تمامًا عن Firebase. ليس نسخة سحابية ولا يحمي السجل بكلمة مرور. لا توجد بيانات تجريبية مزروعة في التطبيق. استخدم التصدير للاحتفاظ بنسخة احتياطية. لا يجري رفع السجل المحلي أو دمجه تلقائيًا مع السحابة.

ابدأ بإنشاء عام دراسي وتعيينه العام الحالي، ثم مجموعة، ثم طلاب وعضويات مجموعات. أنشئ الحصص والاختبارات والواجبات، وسجّل الحضور والدرجات من «الحضور والتقييم». النقاط والشارات والاستبدال من «إدارة النقاط».

## التشغيل السحابي

إعدادات FlutterFire الموجودة تربط التطبيق بمشروع `dars-59a1a`. تسجيل الدخول محمي بمعرف حساب المعلم `OWNER_UID`؛ قواعد Firestore ودوال الخادم تتحقق من المالك بشكل مستقل عن الواجهة.

1. الحساب hossamezzat199@gmail.com أُنشئ بالفعل وضُبط OWNER_UID. استخدم «نسيت كلمة المرور؟» لضبط كلمة المرور بنفسك؛ لا تضعها في ملفات المشروع.
2. فعّل Blaze بنفسك للنشر عبر Cloud Functions، مع ضبط ميزانية وتنبيهات التكلفة حسب رغبتك.
3. باستخدام Application Default Credentials في بيئة إدارية موثوقة، نفّذ من مجلد `functions`:
   `node scripts/provision-owner.js YOUR_OWNER_UID`
4. ضع `OWNER_UID=YOUR_OWNER_UID` في `functions/.env.dars-59a1a` (مستبعد من Git).
5. انسخ `config/production.example.json` إلى `config/production.local.json` وضع UID الحقيقي.
6. `flutter build web --dart-define-from-file=config/production.local.json`
7. بعد نجاح الاختبارات: `firebase deploy --project dars-59a1a --only firestore,functions,hosting`

الدوال منشورة عند تفعيلها في `europe-west1`. لا توجد مفاتيح حساب خدمة داخل تطبيق Flutter. إعداد الويب وحده لا ينشر الدوال ولا يمنح الوصول إلى البيانات.

## الاختبارات

```sh
dart run build_runner build
dart format lib test
flutter analyze
flutter test
npm --prefix functions ci
npm --prefix functions test
firebase emulators:exec --only firestore --project demo-genuis "npm --prefix functions run test:rules && npm --prefix functions run test:integration"
flutter build web
```

تحتاج اختبارات المحاكي Java 21 أو أحدث. بيانات الاختبار في مشروع محاكي `demo-genuis` فقط. `functions` يستهدف Node 22. لا تعدّل ملفات Freezed/JSON المولّدة يدويًا.

## الحدود الحالية

النشر الخلفي واختبار القبول بحساب المعلم ينتظران تفعيل Blaze. راجع `docs/STATUS.md` للاختبارات والميزات المتبقية، و`docs/ARCHITECTURE.md` لمخطط البيانات والحماية. تشغيل السحابة فعليًا يحتاج حساب المعلم، نشر الدوال والقواعد والفهارس، ثم اختبار قبول بحسابه.

## القواعد الآلية والاستعادة الكبيرة

من الإعدادات فعّل فقط قواعد النقاط والشارات التي تريدها. لا قواعد تلقائية افتراضية ولا خصومات صامتة. نقاط السجلات القديمة تحتفظ بقواعدها، والتصحيحات تضاف إلى الدفتر دون إعادة كتابة الماضي. التفاصيل في docs/STATUS.md.

لإكمال النشر بعد تفعيل Blaze: `./scripts/deploy-production.sh`. للاستعادة الإدارية الكبيرة: docs/LARGE_BACKUPS.md.
