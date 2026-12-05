# مواصلاتي (Mwasalati / `busui`)

تطبيق Flutter للتنقل بالمواصلات العامة في صنعاء، اليمن. واجهة عربية (RTL) مع لوحة تحكم للمشرف العام.

## المميزات
- عرض خطوط الباصات القريبة على الخريطة (Google Maps).
- تخطيط الرحلات: مشي، خط مباشر، أو مع تحويلة/تحويلتين (محرك مسارات يعمل في Isolate).
- بحث عن المعالم بالعربية (مع تطبيع النص).
- المفضلة محفوظة محليًا (`SharedPreferences`) بدون تسجيل دخول.
- لوحة تحكم للمشرف: إدارة الخطوط والاتجاهات والمعالم والإصدارات.
- وضع فاتح/داكن، وعمل دون اتصال بالبيانات الأولية (Seed).

## التقنيات
Flutter 3 / Dart ^3.6، Firebase (Firestore, Crashlytics)، `google_maps_flutter`، `geolocator`، `provider`، `shared_preferences`، `flutter_dotenv`.

## هيكل المشروع
```
lib/
  core/      models, repositories, services (route engine, maps), theme, widgets
  features/  home, plan, favorites, more, admin, connectivity
test/        اختبارات الوحدات والواجهات
docs/        مخطط Firestore v1.1 وخطة تحسين الواجهة
```

## التشغيل
1. أنشئ ملف `.env` في جذر المشروع:
   ```
   GOOGLE_MAPS_API_KEY=your_key_here
   ```
2. أضف `android/app/google-services.json` الخاص بمشروع Firebase.
3. نفّذ:
   ```bash
   flutter pub get
   flutter run
   ```

## الجودة
```bash
flutter analyze
flutter test
```

## قاعدة البيانات
7 مجموعات: `cities`, `bus_lines`, `route_directions`, `landmarks`, `admins`, `settings`, `transport_versions`. التفاصيل في [docs/Mwasalati_Firestore_Architecture_v1.1.md](docs/Mwasalati_Firestore_Architecture_v1.1.md).
