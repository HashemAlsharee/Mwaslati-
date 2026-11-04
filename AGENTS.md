# AGENTS.md — Mwasalati Architectural & Coding Guidelines

> **Single Source of Truth (SSOT):** `docs/Mwasalati_Firestore_Architecture_v1.1.md`
> Every agent, developer, or automated workflow modifying this repository MUST strictly adhere to the rules below. No deviations are permitted without a formal architecture revision.

---

## 1. Software Architecture (Clean Architecture + Repository Pattern + SOLID)

1. **Layered Clean Architecture:**
   - **Domain Layer (`lib/domain/` or feature-scoped `domain/`):** Pure Dart entities, value objects, enums, repository interfaces (contracts), and domain use cases / routing services. Zero dependency on Flutter UI or Firebase SDKs (except `GeoPoint` if mapped at the data boundary, preferably mapped to domain coordinates).
   - **Data Layer (`lib/data/` or feature-scoped `data/`):** Firestore data sources, local storage data sources (`SharedPreferences`), DTOs/Models (`fromFirestore` / `toFirestore`), and concrete Repository implementations.
   - **Presentation Layer (`lib/features/` & `lib/core/widgets/`):** Screens, UI widgets, and state management (`Provider` / `ChangeNotifier` or ViewModels). UI components **MUST NEVER** call `FirebaseFirestore.instance` or HTTP APIs directly.
2. **Repository Pattern:**
   - All data access (Firestore queries, local favorites persistence, system settings) must be abstracted behind Repository interfaces and injected into consumers.
3. **SOLID Principles:**
   - **S (Single Responsibility):** Separate UI rendering, state management, geospatial/routing math, and Firestore I/O into focused classes.
   - **O (Open/Closed):** Design entities and routing algorithms to support multi-city expansion (`cityId`) and future direction types without modifying core logic.
   - **L (Liskov Substitution) & I (Interface Segregation):** Keep repository contracts lean and segregated (e.g., Guest Read Operations vs. Super Admin CRUD Operations).
   - **D (Dependency Inversion):** High-level presentation and routing logic must depend on abstractions (repositories/interfaces), not concrete Firebase implementations.

---

## 2. Literal Compliance with Firestore Architecture v1.1 (SSOT)

All database operations, models, and queries **MUST** strictly match the **7 physical collections**, field names (camelCase), and enumerations defined in `docs/Mwasalati_Firestore_Architecture_v1.1.md`. **Audit logs (`audit_logs`) are explicitly excluded in v1.1.**

### 2.1 The 7 Physical Collections & Exact Field Schemas

1. **`cities`** (Doc ID: `cityId`, e.g., `sanaa`, `aden`, `taiz`, `ibb`)
   - Fields: `cityId` (String), `nameAr` (String), `nameEn` (String), `country` (String, e.g., `"YE"`), `status` (Enum: `ACTIVE` | `ARCHIVED`), `versionId` (String), `createdAt` (Timestamp), `updatedAt` (Timestamp), `createdBy` (String), `updatedBy` (String).

2. **`bus_lines`** (Doc ID: `lineId`)
   - Stores line metadata only (no route geometry).
   - Fields: `lineId` (String), `lineCode` (String, e.g., `"SAN-015"`), `cityId` (String), `nameAr` (String), `nameEn` (String), `routeColor` (String, hex e.g., `"#1976D2"`), `status` (Enum: `ACTIVE` | `ARCHIVED`), `versionId` (String), `createdAt` (Timestamp), `updatedAt` (Timestamp), `publishedAt` (Timestamp, nullable/optional), `createdBy` (String), `updatedBy` (String).

3. **`route_directions`** (Doc ID: `directionId`)
   - Top-level collection storing directional paths (`GO` / `BACK`) and geometry as **Encoded Polyline**.
   - Fields: `directionId` (String), `lineId` (String), `cityId` (String), `direction` (Enum: `GO` | `BACK`), `displayNameAr` (String), `displayNameEn` (String), `startLandmarkId` (String), `endLandmarkId` (String), `encodedPolyline` (String), `landmarkIds` (`List<String>`), `fare` (Map/Object: `{"amount": num, "currency": String}`), `distanceKm` (double), `estimatedMinutes` (int), `status` (Enum: `ACTIVE` | `ARCHIVED`), `versionId` (String), `createdAt` (Timestamp), `updatedAt` (Timestamp), `createdBy` (String), `updatedBy` (String).

4. **`landmarks`** (Doc ID: `landmarkId`)
   - Independent top-level searchable landmarks collection.
   - Fields: `landmarkId` (String), `cityId` (String), `nameAr` (String), `nameEn` (String), `category` (Enum), `location` (`GeoPoint`), `status` (Enum: `ACTIVE` | `ARCHIVED`), `createdAt` (Timestamp), `updatedAt` (Timestamp), `createdBy` (String), `updatedBy` (String).

5. **`admins`** (Doc ID: `uid`)
   - Fields: `uid` (String), `email` (String), `role` (Enum: `SUPER_ADMIN`), `status` (Enum: `ACTIVE` | `ARCHIVED`), `createdAt` (Timestamp).

6. **`settings`** (Single Document ID: `general`)
   - Fields: `transferThreshold` (int, e.g., `150`), `walkingThreshold` (int, e.g., `500`), `maintenanceMessage` (String), `currentVersionId` (String), `enabledCities` (`List<String>`), `updatedAt` (Timestamp), `updatedBy` (String).

7. **`transport_versions`** (Doc ID: `versionId`)
   - Constraint: Exactly one document may have `published == true`.
   - Fields: `versionId` (String), `description` (String), `published` (bool), `publishedAt` (Timestamp), `createdAt` (Timestamp), `createdBy` (String).

### 2.2 Mandatory Enumerations (Exact Uppercase Strings in Firestore)

- **Record Status (`status`):** `ACTIVE`, `ARCHIVED` (Soft delete only; never hard-delete transportation entities).
- **Route Direction (`direction`):** `GO`, `BACK`.
- **Landmark Category (`category`):** `EDUCATION`, `HOSPITAL`, `GOVERNMENT`, `MARKET`, `MALL`, `PARK`, `STATION`, `OTHER`.
- **Admin Role (`role`):** `SUPER_ADMIN`.

### 2.3 User & Favorites Scope
- End users are **Guest Users** (no end-user authentication).
- Favorites **MUST** be persisted locally on the device (e.g., `SharedPreferences`), never in Firestore.

---

## 3. Arabic (RTL) First UI & Localization

- **Primary Interface:** Arabic (`Locale('ar')`) with strict Right-to-Left (`TextDirection.rtl`) layout across all screens, dialogs, bottom sheets, and overlays.
- **Typography & Formatting:** Use the `Cairo` font family consistently. Distances and durations must be formatted naturally in Arabic (`م`, `كم`, `دقيقة`) while supporting `nameAr` / `displayNameAr` as primary display fields (and `nameEn` / `displayNameEn` where bilingual support is needed).

---

## 4. Preservation of Core Routing & Geospatial Algorithms

When refactoring `RouteService` and `MapsService` to work with `RouteDirection` (`encodedPolyline`) and independent `Landmark` entities:
1. **Direct Route Calculation:** Do not break proximity detection (point-to-line-segment projection) or polyline segment extraction between origin and destination.
2. **Dynamic Transfer Routes (1-Transfer & 2-Transfer):** Preserve the algorithmic transfer point detection (adaptive sampling, duplicate suppression within 30m, threshold configurable via `settings/general.transferThreshold` defaulting to 150m) and sorting priority (fewer transfers first, then shortest total distance).
3. **Walking Threshold & Distance Math:** Preserve Haversine distance calculations (`Geolocator.distanceBetween`), point-to-segment projection math, and walking route suggestion (`settings/general.walkingThreshold` defaulting to 500m).
4. **Encoded Polyline Conversion:** Ensure lossless encoding and decoding between `encodedPolyline` strings in `route_directions` and `List<LatLng>` used by the geospatial algorithms and Google Maps `Polyline` widgets.
