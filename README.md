 rebuild-ui/ux
﻿<div dir="rtl">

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
=======
<div align="center">

# 🚌 مواصلاتي — دليل باصات اليمن

**تطبيق Flutter يعرض خطوط الباصات اليمنية على خريطة تفاعلية، ويحدد أقرب الخطوط إلى موقعك، ويخطط المسارات مع محطات التبديل**

<img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.27-02569B?style=flat-square&logo=flutter">
<img alt="Dart" src="https://img.shields.io/badge/Dart-3.6-0175C2?style=flat-square&logo=dart">
<img alt="Platforms" src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Desktop-informational?style=flat-square">
<img alt="License" src="https://img.shields.io/badge/license-MIT-4CCC93?style=flat-square">
<img alt="PRs Welcome" src="https://img.shields.io/badge/PRs-welcome-brightgreen?style=flat-square">

</div>

---

## 📖 نظرة عامة

**مواصلاتي** هو تطبيق للهواتف الذكية يساعد سكان اليمن على التنقل بالباصات بكل سهولة. يعرض التطبيق خطوط الباصات على خريطة تفاعلية باستخدام Google Maps، ويحدد خط الباص الأقرب إلى موقعك الحالي، ويساعدك على الوصول إلى وجهتك عبر التخطيط الذكي للمسارات — بما في ذلك المسارات التي تتطلب التبديل بين أكثر من خط.

واجهة التطبيق باللغة العربية بالكامل مع دعم اتجاه RTL، وتصميم مخصص يستهدف المستخدم اليمني.

## ✨ المميزات

| الميزة | الوصف |
|--------|-------|
| 🗺️ **خريطة تفاعلية** | عرض خطوط الباصات على Google Maps مع المعالم والنقاط الرئيسية لكل خط |
| 📍 **تحديد الموقع** | العثور على أقرب خطوط الباص إلى موقعك الحالي باستخدام حساب المسافة الدائرية العظمى (Haversine) |
| 🔄 **تخطيط المسارات** | حساب أفضل مسار إلى وجهتك، مع دعم التبديل بين الخطوط ونقاط التحويل |
| ⭐ **المفضلة** | حفظ الخطوط والمحطات المفضلة لديك للوصول السريع إليها |
| 📡 **فحص الاتصال** | شاشة تحقق من الاتصال بالإنترنت عند بدء التطبيق مع دعم إعادة المحاولة |
| 📱 **توافق شامل** | يعمل على Android وiOS والويب وسطح المكتب (Windows/macOS/Linux) |
| 🌙 **وضعان للعرض** | دعم الوضع الفاتح والداكن مع خط Cairo العربي |

## 📸 لقطات الشاشة

<!-- أضف لقطات شاشة حقيقية من التطبيق: التقط 3-4 صور للشاشات الرئيسية واحفظها في screenshots/ -->

| الشاشة الرئيسية | الخريطة | تخطيط المسار |
|:---:|:---:|:---:|
| <img src="screenshots/home.png" width="230" alt="الشاشة الرئيسية"> | <img src="screenshots/map.png" width="230" alt="الخريطة"> | <img src="screenshots/plan.png" width="230" alt="تخطيط المسار"> |

## 🏗️ البنية المعمارية

التطبيق مبني ببنية نظيفة منظمة حسب المميزات (Feature-based architecture):

```
lib/
├── main.dart                      # نقطة الدخول — تهيئة Firebase وdotenv
├── core/
│   ├── constants.dart             # الثوابت المشتركة
│   ├── providers/
│   │   └── theme_provider.dart    # إدارة الثيم (فاتح/داكن)
│   ├── services/
│   │   ├── api_key_service.dart   # إدارة مفتاح خرائط Google
│   │   ├── connectivity_service.dart # مراقبة الاتصال بالإنترنت
│   │   ├── firestore_service.dart    # قراءة بيانات الخطوط من Firestore
│   │   ├── maps_service.dart         # الموقع والحسابات الجغرافية
│   │   └── route_service.dart        # تخطيط المسارات ونقاط التبديل
│   └── widgets/
│       ├── main_navigation.dart   # شريط التنقل السفلي
│       └── map_widget.dart        # مكوّن الخريطة الموحد
└── features/
    ├── home/          🏠 الشاشة الرئيسية
    ├── plan/          🗺️ تخطيط المسار
    ├── favorites/     ⭐ المفضلة
    ├── connectivity/  📡 فحص الاتصال
    └── more/          ℹ️ معلومات أكثر (من نحن، تواصل معنا)
```

```mermaid
graph LR
    A[الشاشات Features] --> B[MainNavigation]
    B --> C[MapWidget]
    A --> D[MapsService]
    A --> E[FirestoreService]
    A --> F[RouteService]
    D --> G[Google Maps]
    E --> H[Firestore DB]
    F --> E
    F --> D
```

### القرارات التقنية

| القرار | السبب |
|--------|-------|
| **Firestore لقراءة البيانات** | تحديث الخطوط لحظياً دون إصدار نسخة جديدة من التطبيق |
| **Provider لإدارة الحالة** | خفيف وبسيط ومناسب لحجم التطبيق |
| **flutter_dotenv للأسرار** | فصل مفاتيح API عن الكود المصدري |
| **Firebase Crashlytics** | تتبع الأخطاء في أجهزة المستخدمين الحقيقية |

## ⚙️ التشغيل محلياً

### المتطلبات

- [Flutter SDK](https://flutter.dev) (3.6+)
- حساب Firebase مع مشروع مفعّل
- مفتاح Google Maps API

### خطوات التشغيل

```bash
# 1. استنساخ المستودع
git clone https://github.com/HashemAlsharee/Mwaslati-.git
cd Mwaslati-

# 2. تثبيت المكتبات
flutter pub get

# 3. إعداد المتغيرات البيئية
cp .env.example .env
# عدّل GOOGLE_MAPS_API_KEY في ملف .env بمفتاحك الخاص

# 4. تشغيل التطبيق
flutter run
```

> ⚠️ **ملاحظة أمان:** لا تشارك أبداً ملف `.env` الحقيقي — الملف `.env.example` يوضح القيم المطلوبة فقط. إن وجدت مفاتيحاً سابقة مسرّبة في تاريخ المستودع، أنشئ مفتاح Google Maps جديداً من [Google Cloud Console](https://console.cloud.google.com) وقيّد استخدامه بمعرّف تطبيقك (Application restrictions).

## 🗂️ دليل الوثائق

| الملف | الوصف |
|-------|-------|
| [BACKEND_INTEGRATION_README.md](BACKEND_INTEGRATION_README.md) | تكامل الخادم الخلفي: الخرائط وFirestore وكشف القرب |
| [FIRESTORE_SAMPLE_DATA.md](FIRESTORE_SAMPLE_DATA.md) | بنية بيانات Firestore المطلوبة لتشغيل التطبيق |
| [GOOGLE_API_SETUP.md](GOOGLE_API_SETUP.md) | خطوات إعداد مفتاح Google Maps API |
| [CONNECTIVITY_SETUP.md](CONNECTIVITY_SETUP.md) | نظام فحص الاتصال بالإنترنت |
| [TRANSFER_ROUTE_IMPROVEMENTS.md](TRANSFER_ROUTE_IMPROVEMENTS.md) | تحسينات خوارزمية المسارات ونقاط التبديل |
| [IMPLEMENTATION_SUMMARY.md](IMPLEMENTATION_SUMMARY.md) | ملخص التنفيذ الكامل للتطبيق |

## 🛣️ خارطة الطريق

> **الحالة:** التطبيق في مرحلة النسخة 1.0.0

| الأولوية | الميزة |
|----------|--------|
| 🔴 عالية | ربط التطبيق بقاعدة بيانات خطوط الباصات الحقيقية |
| 🟡 متوسطة | دعم البحث عن الخطوط والمحطات بالاسم |
| 🟢 منخفضة | إشعارات بأوقات الوصول المتوقعة |

## 👨‍💻 المطور

**هاشم عصام الشرعي** — [HashemAlsharee](https://github.com/HashemAlsharee)

## 📄 الترخيص

هذا المشروع مرخّص تحت رخصة [MIT](LICENSE).

