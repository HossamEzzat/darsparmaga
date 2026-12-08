# جينيس — متابعة طلاب البرمجة

تطبيق Flutter Web بالعربية وRTL ومظهر داكن لم. حسام عزت — صف ثاني ثانوي • برمجة بكالوريا.

الموقع: https://dars-59a1a.web.app

حساب واحد مشترك للمدرس والمساعدة. البيانات على Firestore.

## التشغيل المحلي (اختبار)

```sh
flutter pub get
flutter run -d chrome --dart-define=LOCAL_PREVIEW=true
```

## البناء والنشر

1. انسخ `config/production.example.json` إلى `config/production.local.json` وضع `OWNER_UID`.
2. تأكد أن `private/owner` في Firestore يطابق نفس الـ UID (`functions/scripts/provision-owner.js`).
3. `./scripts/deploy-production.sh`

## الاستخدام

- أضف طلابك من الرئيسية.
- سجّل حضور اليوم، الواجبات، والامتحانات والكويزات.
- عند انتهاء الدفعة: صدّر نسخة ثم ابدأ دفعة جديدة من الإعدادات.

لا حاجة لإنشاء أعوام أو مجموعات يدويًا.
