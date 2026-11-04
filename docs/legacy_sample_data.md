# Legacy Sample Bus Data (Pre-v1.1 Architecture)

> **Note:** This file preserves sample bus data extracted from the legacy `FIRESTORE_SAMPLE_DATA.md` and `lib/core/services/firestore_service.dart` before migrating to **Mwasalati Firestore Architecture v1.1**. It is kept temporarily as a reference for building the v1.1 Seeding scripts (`cities`, `bus_lines`, `route_directions`, `landmarks`, `settings`, `transport_versions`).

---

## 1. Sana'a Real & Sample Bus Data (from `firestore_service.dart`)

### Line SNA1: ميدان التحرير - صنعاء القديمة (Al-Tahrir Square - Old City)
- **Code / ID:** `SNA1`
- **Name (AR):** خط 1: ميدان التحرير - صنعاء القديمة
- **Name (EN):** Line 1: Tahrir Square - Old City
- **Polyline Coordinates:**
  - `(15.3522, 44.1917)` — Al-Tahrir Square
  - `(15.3545, 44.1985)` — Near Kuwait Hospital
  - `(15.3560, 44.2040)` — Main road
  - `(15.3575, 44.2120)` — Bab al-Yaman
- **Landmarks (GO):**
  - `ميدان التحرير` : `(15.3522, 44.1917)`
  - `شارع تعز` : `(15.3545, 44.1985)`
  - `باب اليمن` : `(15.3575, 44.2120)`
- **Landmarks (BACK):**
  - `باب اليمن` : `(15.3575, 44.2120)`
  - `شارع تعز` : `(15.3545, 44.1985)`
  - `ميدان التحرير` : `(15.3522, 44.1917)`

---

### Line SNA2: شارع حدة - جولة السبعين (Hadda Street - Sabaa Roundabout)
- **Code / ID:** `SNA2`
- **Name (AR):** خط 2: شارع حدة - جولة السبعين
- **Name (EN):** Line 2: Hadda St - Sabaa R/A
- **Polyline Coordinates:**
  - `(15.3288, 44.1883)` — Hadda Street
  - `(15.3350, 44.1920)` — Mid Hadda
  - `(15.3420, 44.1970)` — Near Al-Sabeen Park
  - `(15.3455, 44.2045)` — Sabaa Roundabout
- **Landmarks (GO):**
  - `بداية شارع حدة` : `(15.3288, 44.1883)`
  - `مستشفى لبنان` : `(15.3350, 44.1920)`
  - `جولة السبعين` : `(15.3455, 44.2045)`
- **Landmarks (BACK):**
  - `جولة السبعين` : `(15.3455, 44.2045)`
  - `مستشفى لبنان` : `(15.3350, 44.1920)`
  - `نهاية شارع حدة` : `(15.3288, 44.1983)`

---

### Line SNA3: سيتي مارت - الرويشان (City Mart - Al-Ruwishan)
- **Code / ID:** `SNA3`
- **Name (AR):** سيتي مارت - الرويشان
- **Name (EN):** City Mart - Al-Ruwishan
- **Landmarks (GO & BACK):**
  - `seeds` : `(15.341855, 44.191275)`
  - `rwishan` : `(15.334728, 44.198575)`
- **Detailed Polyline Coordinates (92 points):**
```json
[
  {"lat": 15.35988, "lng": 44.18915},
  {"lat": 15.35913, "lng": 44.18912},
  {"lat": 15.35895, "lng": 44.18912},
  {"lat": 15.35805, "lng": 44.1891},
  {"lat": 15.35802, "lng": 44.18909},
  {"lat": 15.35746, "lng": 44.18907},
  {"lat": 15.3573, "lng": 44.18906},
  {"lat": 15.35728, "lng": 44.18906},
  {"lat": 15.35674, "lng": 44.18904},
  {"lat": 15.35664, "lng": 44.18904},
  {"lat": 15.35569, "lng": 44.18901},
  {"lat": 15.3555, "lng": 44.18901},
  {"lat": 15.35525, "lng": 44.18901},
  {"lat": 15.35471, "lng": 44.18899},
  {"lat": 15.35443, "lng": 44.18899},
  {"lat": 15.3538, "lng": 44.18898},
  {"lat": 15.35329, "lng": 44.18897},
  {"lat": 15.35275, "lng": 44.18895},
  {"lat": 15.35271, "lng": 44.18895},
  {"lat": 15.35179, "lng": 44.18893},
  {"lat": 15.35134, "lng": 44.18892},
  {"lat": 15.35119, "lng": 44.18892},
  {"lat": 15.35095, "lng": 44.18893},
  {"lat": 15.35089, "lng": 44.18893},
  {"lat": 15.35077, "lng": 44.18894},
  {"lat": 15.35045, "lng": 44.189},
  {"lat": 15.35036, "lng": 44.18901},
  {"lat": 15.34998, "lng": 44.18908},
  {"lat": 15.34948, "lng": 44.18919},
  {"lat": 15.34898, "lng": 44.1893},
  {"lat": 15.34881, "lng": 44.18933},
  {"lat": 15.34845, "lng": 44.1894},
  {"lat": 15.34828, "lng": 44.18943},
  {"lat": 15.34739, "lng": 44.18959},
  {"lat": 15.34721, "lng": 44.18963},
  {"lat": 15.34719, "lng": 44.18954},
  {"lat": 15.34693, "lng": 44.18958},
  {"lat": 15.34673, "lng": 44.18963},
  {"lat": 15.34626, "lng": 44.18975},
  {"lat": 15.34586, "lng": 44.18989},
  {"lat": 15.34533, "lng": 44.19006},
  {"lat": 15.34521, "lng": 44.1901},
  {"lat": 15.34508, "lng": 44.19014},
  {"lat": 15.34469, "lng": 44.19025},
  {"lat": 15.3445, "lng": 44.19025},
  {"lat": 15.34418, "lng": 44.19035},
  {"lat": 15.34415, "lng": 44.19035},
  {"lat": 15.34411, "lng": 44.19037},
  {"lat": 15.34408, "lng": 44.19038},
  {"lat": 15.34404, "lng": 44.19039},
  {"lat": 15.34398, "lng": 44.19042},
  {"lat": 15.34381, "lng": 44.19047},
  {"lat": 15.3433, "lng": 44.19064},
  {"lat": 15.34296, "lng": 44.19076},
  {"lat": 15.3422, "lng": 44.19101},
  {"lat": 15.3419, "lng": 44.19112},
  {"lat": 15.34144, "lng": 44.19131},
  {"lat": 15.34114, "lng": 44.19142},
  {"lat": 15.34111, "lng": 44.19143},
  {"lat": 15.3406, "lng": 44.19161},
  {"lat": 15.34014, "lng": 44.19174},
  {"lat": 15.33965, "lng": 44.19189},
  {"lat": 15.33945, "lng": 44.19195},
  {"lat": 15.33851, "lng": 44.19228},
  {"lat": 15.33809, "lng": 44.19246},
  {"lat": 15.3375, "lng": 44.19265},
  {"lat": 15.33746, "lng": 44.19266},
  {"lat": 15.33686, "lng": 44.19287},
  {"lat": 15.33664, "lng": 44.19294},
  {"lat": 15.33661, "lng": 44.19295},
  {"lat": 15.3361, "lng": 44.19314},
  {"lat": 15.33567, "lng": 44.19328},
  {"lat": 15.33536, "lng": 44.1934},
  {"lat": 15.33517, "lng": 44.19345},
  {"lat": 15.33505, "lng": 44.19352},
  {"lat": 15.33493, "lng": 44.19361},
  {"lat": 15.33492, "lng": 44.19372},
  {"lat": 15.3349, "lng": 44.1941},
  {"lat": 15.3349, "lng": 44.19416},
  {"lat": 15.33486, "lng": 44.19482},
  {"lat": 15.33484, "lng": 44.19536},
  {"lat": 15.33484, "lng": 44.19547},
  {"lat": 15.33481, "lng": 44.19603},
  {"lat": 15.3348, "lng": 44.19626},
  {"lat": 15.33478, "lng": 44.19678},
  {"lat": 15.33477, "lng": 44.19682},
  {"lat": 15.33474, "lng": 44.19752},
  {"lat": 15.33474, "lng": 44.19756},
  {"lat": 15.33473, "lng": 44.19784},
  {"lat": 15.33472, "lng": 44.19803},
  {"lat": 15.33471, "lng": 44.19822},
  {"lat": 15.3347, "lng": 44.19845}
]
```

---

### Line SNA4: جامعة صنعاء - باب اليمن (Sana'a University - Bab al-Yaman)
- **Code / ID:** `SNA4`
- **Name (AR):** جامعه صنعاء - باب اليمن
- **Name (EN):** Sana'a University - Bab al-Yaman
- **Landmarks (GO):**
  - `بداية شارع حدة` : `(15.3288, 44.1883)`
  - `مستشفى لبنان` : `(15.3350, 44.1920)`
  - `جولة السبعين` : `(15.3455, 44.2045)`
- **Landmarks (BACK):**
  - `جولة السبعين` : `(15.3455, 44.2045)`
  - `مستشفى لبنان` : `(15.3350, 44.1920)`
  - `نهاية شارع حدة` : `(15.3288, 44.1883)`
- **Detailed Polyline Coordinates (250 points):**
  Starts at `(15.3648, 44.18944)` and ends at `(15.35041, 44.21497)` (preserved in `lib/core/services/firestore_service.dart` lines 278-530).

---

### Line SNA5: شارع الزبيري - جولة ريماس (Al-Zubairi St - Rimas Roundabout)
- **Code / ID:** `SNA5`
- **Name (AR):** شارع الزبيري - جولة ريماس
- **Name (EN):** Al-Zubairi St - Rimas R/A
- **Landmarks (GO & BACK):**
  - `بداية شارع حدة` : `(15.344855, 44.197764)`
  - `الديرة مول` : `(15.340480, 44.198689)`
  - `مول الكميم` : `(15.338163, 44.198683)`
  - `السفارة الليبيه` : `(15.330776, 44.198951)`
- **Detailed Polyline Coordinates (44 points):**
  Starts at `(15.34478, 44.19769)` and ends at `(15.32754, 44.19911)` (preserved in `lib/core/services/firestore_service.dart` lines 551-598).

---

## 2. Legacy Sample Document Examples (from `FIRESTORE_SAMPLE_DATA.md`)

```json
{
  "line_id": "AN3",
  "name": "العبور 2 - سنتر الياسمين",
  "polyline": [
    {"latitude": 24.7136, "longitude": 46.6753},
    {"latitude": 24.7236, "longitude": 46.6853},
    {"latitude": 24.7336, "longitude": 46.6953},
    {"latitude": 24.7436, "longitude": 46.7053}
  ],
  "landmarks": {
    "go": [
      {"name": "العبور 2", "location": {"latitude": 24.7136, "longitude": 46.6753}},
      {"name": "موقف اتوبيسات العبور الجديدة", "location": {"latitude": 24.7236, "longitude": 46.6853}},
      {"name": "مدرسة الحرية", "location": {"latitude": 24.7336, "longitude": 46.6953}},
      {"name": "التيسير ماركت", "location": {"latitude": 24.7436, "longitude": 46.7053}}
    ],
    "back": [
      {"name": "سنتر الياسمين", "location": {"latitude": 24.7436, "longitude": 46.7053}},
      {"name": "شارع 49", "location": {"latitude": 24.7336, "longitude": 46.6953}},
      {"name": "موقف اتوبيسات العبور الجديدة", "location": {"latitude": 24.7236, "longitude": 46.6853}},
      {"name": "العبور 2", "location": {"latitude": 24.7136, "longitude": 46.6753}}
    ]
  },
  "active": true,
  "created_at": "2024-01-01T00:00:00Z"
}
```
