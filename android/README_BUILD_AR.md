# ملفات بناء Android – الصفى الإسلامي

## إصدارات أدوات البناء
- Flutter: `3.50.1` في GitHub Actions.
- Android Gradle Plugin: `9.1.1`.
- Gradle: `9.3.1` (متوافق مع الحد الأدنى الذي يطلبه Flutter 3.50).
- Kotlin Gradle Plugin: `2.4.10`.
- Java: `17`.

تتطابق نسخة Gradle في `gradle-wrapper.properties` مع المشغّلين `gradlew` و`gradlew.bat`. يقوم المشغّل بتنزيل النسخة المحددة عند أول تشغيل، ولا يعتمد على Gradle قديم مثبت مسبقاً على جهاز البناء.

## البناء محلياً
من جذر المشروع:
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

الناتج:
`build/app/outputs/flutter-apk/app-release.apk`

## البناء عبر GitHub Actions
ارفع محتويات مجلد `Al-Safa` إلى المستودع، ثم افتح تبويب **Actions**. يبدأ سير العمل تلقائياً عند الدفع إلى `main` أو `master`، ويمكن تشغيله يدوياً عبر **Run workflow**. يقوم بفحص نسخة Gradle الفعلية عبر `android/gradlew --version` ثم ينفذ جلب الحزم والتحليل والاختبارات وبناء APK.

بعد نجاح التشغيل، نزّل `al-safa-release-apk` من قسم **Artifacts** في صفحة التشغيل.

## متطلبات البناء المحلي
- Flutter 3.50.1 أو إصدار أحدث متوافق.
- Android SDK ومكونات Build Tools المطلوبة بواسطة Android Gradle Plugin.
- JDK 17 أو أحدث.
- اتصال إنترنت في أول تشغيل لتنزيل Gradle والحزم.

ملاحظة: لم يتم إرفاق `gradle-wrapper.jar`؛ المشروع يستخدم مشغّل shell وWindows صغيراً ينزّل إصدار Gradle المطابق لملف الخصائص. لا تشغّل أمر `gradle wrapper` يدوياً من Gradle النظام القديم؛ هذا كان سبب فشل خطوة التوليد السابقة.
