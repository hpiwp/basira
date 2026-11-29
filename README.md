# بصيرة — طريقة التشغيل

## 1) أنشئ مشروع Flutter فاضي (مرة وحدة)
افتح Terminal وكتب:

    flutter create --org com.basira basira
    cd basira

## 2) انسخ ملفاتي فوق مشروعك
فك الضغط عن الملف، وانسخ هدول فوق مجلد `basira` (اختر Replace/استبدال):
- مجلد `lib`
- مجلد `test`
- مجلد `android`
- ملف `pubspec.yaml`

## 3) عدّل minSdk (مهم)
افتح `android/app/build.gradle.kts` (أو `build.gradle`) ودوّر على `minSdk`:
- إذا بالـ kts:  `minSdk = 24`
- إذا بالـ groovy:  `minSdkVersion 24`
(بدّل `flutter.minSdkVersion` بالرقم 24)

## 4) شغّل
    flutter pub get
    flutter run                      # على موبايل متوصل (USB Debugging)
    flutter build apk --release --no-shrink

ملف الـ APK بيطلع هون:
`build/app/outputs/flutter-apk/app-release.apk`

## إذا طلع خطأ
انسخ نص الخطأ كامل وابعتهولي.

## شو جاهز بهالنسخة
- الرئيسية: زر صوتي كبير (كم الساعة، اقرأ لي، شو قدامي، وين المفاتيح...)
- وصول سريع: أزرار كبيرة، وبتختارها من الإعدادات
- أرقام مهمة: أضف/عدّل/احذف، نجمة = مفضل (للاتصال السريع ونداء النجدة)
- اقرأ لي: نص إنجليزي (ML Kit)
- شو قدامي: التعرف على الأشياء بالكاميرا
- لون لبسي: خوارزمية ألوان
- أغراضي: "حطيت المفاتيح في الدرج" ← "وين المفاتيح؟"
- نجدة: هزّ الهاتف 3 مرات أو زر النجدة

## حدود هالنسخة (بنكملها بالمرحلة الجاية)
- قراءة العربي (OCR) مو مضافة بعد (Tesseract)
- "شو قدامي" بيسمّي الأشياء بس ما بيحدد يمين/يسار
- النجدة والاتصال بيفتحوا تطبيق الرسائل/الاتصال والرقم جاهز، وانت بتضغط إرسال/اتصال
- هزّة النجدة بتشتغل والتطبيق مفتوح

## تشغيل المشروع من الكود المصدري (للجامعة/التطوير)

### المتطلبات
- Flutter SDK (مثبت على الجهاز)
- Git LFS (`git lfs install`) — ضروري لتحميل موديلات الصوت الكبيرة

### الخطوات
```bash
git clone https://github.com/hpiwp/basira.git
cd basira
git lfs pull          # ينزّل ملفات ONNX الكبيرة (~160MB)
flutter pub get
flutter run           # أو: flutter build apk --debug
```

### مفاتيح API (اختيارية)
التطبيق يعمل بدونها — يُعطَّل التعرف السحابي (Groq) ومساعد Gemini فقط،
بينما التعرف الصوتي المحلي (Whisper مدمج) والتذكيرات والأغراتف والأرقام
والاتصال الفوري كلها شغالة.

لتمرير المفاتيح وقت البناء:
```bash
flutter build apk --debug ^
  --dart-define=GROQ_KEY=gsk_xxx ^
  --dart-define=GEMINI_KEY=xxx
```
