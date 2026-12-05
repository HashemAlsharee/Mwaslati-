<div dir="rtl">

# 🚌 مواصلاتي (Mwasalati)

**تطبيق Flutter للتنقل بالمواصلات العامة في أمانة العاصمة صنعاء، اليمن.**
واجهة عربية بالكامل (RTL)، خطط رحلتك بالباصات، ابحث عن أي مكان في صنعاء، وتصفّح 194 مسار باص حقيقي — مع لوحة تحكم للمشرف العام.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)
![Dart](https://img.shields.io/badge/Dart-%5E3.6-0175C2?logo=dart)
![Firebase](https://img.shields.io/badge/Firebase-Firestore%20%7C%20Crashlytics-FFCA28?logo=firebase)
![Tests](https://img.shields.io/badge/tests-92%20passing-brightgreen)
![License](https://img.shields.io/badge/license-MIT-blue)

---

## ✨ المميزات

### 🗺️ الخريطة
- خريطة **Google Maps الرسمية** بكامل تفاصيلها (الأماكن، المحلات، الشوارع، المباني) في الوضعين الفاتح والداكن.
- زر للتبديل بين **الخريطة العادية** و**القمر الصناعي مع الأسماء (Hybrid)**.
- شاشة «ابدأ» تعرض خريطة نظيفة؛ لا يُرسم أي مسار إلا عند الضغط على **«عرض في الخريطة»** لخط معيّن.

### 🧭 تخطيط الرحلات (شاشة «خطط»)
- **وجهة بمسار مباشر:** يُعرض مسار واحد فقط — الأقرب والأسرع بعد مقارنة جميع الخطوط المباشرة (مسافة المشي + طول الركوب).
- **وجهة تحتاج تحويلاً:** تظهر خيارات حقيقية غير مكررة (1 إلى 3 فقط حسب المتاح) بتصنيفات صادقة:

  | التصنيف | متى يظهر |
  |---|---|
  | الأقرب والأسرع | الخيار الأول دائماً |
  | الأقل مشياً | يوفّر 60 م مشياً أو أكثر |
  | تبديل أسهل | نقطة التحويل ≤ 25 م وأقصر بوضوح |
  | أقصر مسافة | أقصر بـ 300 م أو أكثر |
  | الأقل تكلفة | أجرة أقل فعلاً |
  | مسار بديل | بديل عملي بخطوط مختلفة |

- تُعرض لكل خيار: **المسافة الكلية**، مسافة المشي، أرقام الخطوط، والأجرة.
- المشي المباشر يُقترح تلقائياً للمسافات القصيرة (< 500 م).
- المحرك نقي بلغة Dart ويعمل في **Isolate** منفصل لعدم تجميد الواجهة.

### 🔍 البحث عن الأماكن (حقلا «من» و«إلى»)
- بحث حي عن **أي مكان أو شارع أو حي** داخل **أمانة العاصمة صنعاء وضواحيها فقط**.
- البحث متعدد المستويات:
  1. **Google Places API** (عند تفعيل الفوترة في Google Cloud).
  2. **بديل مجاني تلقائي:** `Geocoder` الأصلي في أندرويد + محرك Photon، ضمن حدود صنعاء، بدون الحاجة لفوترة.
  3. المحطات والفرزات المحلية تظهر بجانب النتائج، وتعمل كاحتياط دون اتصال.
- كل إحداثية تُتحقق ضمن مربع صنعاء قبل اعتمادها.

### 🚌 الخطوط والبيانات
- **194 اتجاه** مجمّعة في **103 خط** (`SNA1`…`SNA103`) بسعة ركاب لكل باص (7 / 14 / 24).
- بحث وفلترة حسب سعة الباص، واتجاه واحد/اتجاهان لكل خط.
- ترتيب الخطوط القريبة حسب المسافة من موقعك.

### ⭐ المفضلة
محفوظة محلياً في `SharedPreferences` — بدون تسجيل دخول وبدون أي كتابة على Firestore.

### 🛠️ لوحة المشرف العام
إدارة الخطوط والاتجاهات والمعالم والإصدارات (`transport_versions`)، مع أرشفة بدل الحذف.

### 🎨 الجودة والوصولية
وضع فاتح/داكن بتباين WCAG، دعم RTL كامل (يفحصه اختبار آلي)، ضبط حجم الخط، وهياكل تحميل (Skeletons).

---

## 🧱 التقنيات

| المجال | الأدوات |
|---|---|
| الإطار | Flutter 3 / Dart ^3.6 |
| الخلفية | Firebase (Cloud Firestore, Crashlytics) |
| الخرائط | `google_maps_flutter`, `geolocator`, `http` |
| الحالة | `provider`, `ChangeNotifier` / `ValueNotifier` |
| التخزين | `shared_preferences`, `flutter_dotenv` |
| أندرويد الأصلي | Kotlin `MethodChannel` لـ `Geocoder` |

---

## 🗂️ هيكل المشروع

```
lib/
  core/
    models/         نماذج البيانات والتعدادات
    repositories/   TransportRepository (كاش + بيانات أولية)
    services/       route_engine, route_service, google_places_service,
                    maps_service, database_seeder_service ...
    data/           بيانات الـ 194 مسار (Dart const)
    theme/          الألوان والخطوط والحركة
    widgets/        مكونات مشتركة
  features/         home, plan, favorites, more, admin, connectivity
assets/data/        sanaa_bus_routes.json (المصدر الأصلي للمسارات)
test/               اختبارات الوحدات والواجهات
docs/               مخطط Firestore v1.1
```

---

## 🚀 التشغيل

### المتطلبات
Flutter 3.x، حساب Firebase، ومفتاح Google Maps.

### الخطوات
1. استنسخ المشروع:
   ```bash
   git clone https://github.com/HashemAlsharee/Mwaslati-.git
   cd Mwaslati-
   ```
2. أنشئ ملف `.env` في جذر المشروع (لا يُرفع إلى Git):
   ```
   GOOGLE_MAPS_API_KEY=your_key_here
   ```
   يُحقن المفتاح في `AndroidManifest.xml` تلقائياً عبر `manifestPlaceholders` في `android/app/build.gradle`.
3. أضف ملف Firebase الخاص بمشروعك: `android/app/google-services.json`.
4. شغّل:
   ```bash
   flutter pub get
   flutter run
   ```

> **ملاحظة عن البحث:** خدمة Places في Google تتطلب تفعيل الفوترة. بدونها يعمل البحث تلقائياً عبر البديل المجاني، لذا لا حاجة لأي إعداد إضافي.

---

## ✅ الاختبارات

```bash
flutter analyze      # يجب أن ينتهي بدون أي ملاحظات
flutter test         # 92 اختباراً
```

تغطي الاختبارات: محرك المسارات وتصنيفاتها، التطابق بين الـ Isolate والمحرك، البحث ومزوّد الأماكن (بما فيه سيناريو رفض الفوترة)، متحكّمات الشاشات، الوضع الداكن، تباين الألوان، وفحص RTL.

---

## 🗄️ قاعدة البيانات (Firestore v1.1)

7 مجموعات: `cities`, `bus_lines`, `route_directions`, `landmarks`, `admins`, `settings`, `transport_versions`.
القواعد الأساسية: قيم التعداد بحروف كبيرة (`ACTIVE` / `ARCHIVED`، `GO` / `BACK`)، حذف ناعم فقط، ونسخة منشورة واحدة كحد أقصى.
التفاصيل: [docs/Mwasalati_Firestore_Architecture_v1.1.md](docs/Mwasalati_Firestore_Architecture_v1.1.md).

عند أول تشغيل على قاعدة فارغة أو غير محدّثة يُنشأ إصدار `v2` من البيانات الأولية تلقائياً (أو من زر الرفع في لوحة المشرف).

---

## 🔐 الأمان

- لا تضع مفاتيح API داخل الكود أو `AndroidManifest.xml`؛ استخدم `.env`.
- قيّد مفتاح Google Maps في Google Cloud (باسم الحزمة `com.hashem.yemenbus` وبصمة SHA-1، وبحصر الـ APIs المستخدمة).
- راجع قواعد Firestore قبل أي نشر للإنتاج.

---

## 🗃️ مصادر البيانات

مسارات الباصات من تجميع مفتوح لشبكة صنعاء (GTFS / OpenStreetMap). بحث الأماكن البديل يستخدم بيانات OpenStreetMap عبر Photon.

## 📄 الرخصة

MIT — راجع ملف [LICENSE](LICENSE).

## 👤 المطوّر

**هاشم الشريعي** — مشروع تخرج، الفصل العاشر.

</div>
