# AGENTS.md — Mwasalati (`busui`)

> **Behavioral Baseline:** Adapted from [`multica-ai/andrej-karpathy-skills`](https://github.com/multica-ai/andrej-karpathy-skills) (`CLAUDE.md` / `karpathy-guidelines`).
> **Database & Domain SSOT:** [`docs/Mwasalati_Firestore_Architecture_v1.1.md`](docs/Mwasalati_Firestore_Architecture_v1.1.md)

---

## Part 1: Behavioral & Coding Guidelines

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

### 1. Think Before Coding
**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity First
**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.
- Ask yourself: *"Would a senior engineer say this is overcomplicated?"* If yes, simplify.

### 3. Surgical Changes
**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it — don't delete it.

When your changes create orphans:
- Remove imports, variables, and functions that **your** changes made unused.
- Don't remove pre-existing dead code unless asked.

**The test:** Every changed line should trace directly to the user's request.

### 4. Goal-Driven Execution
**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- *"Add validation"* → Write tests for invalid inputs, then make them pass.
- *"Fix the bug"* → Write a test that reproduces it, then make it pass.
- *"Refactor X"* → Ensure tests pass before and after.

For multi-step tasks, state a brief plan:
```text
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```
Strong success criteria let you loop independently. Weak criteria (*"make it work"*) require constant clarification.

---

## Part 2: Project Overview & Tech Stack

**Mwasalati (`busui`)** is a Flutter 3+ public transit navigation application (defaulting to Sana'a, Yemen: `15.3694, 44.1910`) with an Arabic-first (`Locale('ar')`), Right-to-Left (`TextDirection.rtl`) UI and a Super Admin management dashboard.

- **SDK & Tooling:** Dart `^3.6.0`, Flutter (`flutter_lints: ^5.0.0` via `analysis_options.yaml`), `flutter_test`, `integration_test`.
- **Backend & Crash Reporting:** `firebase_core`, `cloud_firestore` (project `yemenbus-2c9e3` in `lib/firebase_options.dart`), `firebase_crashlytics`.
- **Maps & Geospatial:** `google_maps_flutter`, `geolocator`, `flutter_polyline_points`, `http`, `url_launcher`.
- **State, Storage & Config:** `provider` (`ThemeProvider`), `ChangeNotifier` / `ValueNotifier` feature controllers, `shared_preferences` (local guest favorites & admin session), `flutter_dotenv` (`.env` asset containing `GOOGLE_MAPS_API_KEY`), `connectivity_plus`, `flutter_svg`, `flutter_localizations`, `intl`.
- **Typography & Assets:** Custom `Cairo` font family (weights 200–900) and app assets declared in `pubspec.yaml`.

---

## Part 3: Architecture & Directory Map

### Entry Point (`lib/main.dart`)
1. Loads `.env` and validates `GOOGLE_MAPS_API_KEY` (records to Crashlytics and rethrows on failure).
2. Initializes Firebase and sets `FlutterError.onError` to Crashlytics.
3. Wraps `MyApp` in `ChangeNotifierProvider<ThemeProvider>`, clamps `MediaQuery.textScaler` (`0.85`–`1.3`), sets `locale: Locale('ar')`, and starts at `ConnectivityScreen`.

### Core Layer (`lib/core/`)
- **`models/`**: Data models & enums (`models.dart` barrel):
  - `city_model.dart`, `bus_line_model.dart`, `route_direction_model.dart`, `landmark_model.dart`, `admin_model.dart`, `settings_model.dart`, `transport_version_model.dart`, `transport_enums.dart`, `bus_route_composite.dart`, `map_layers.dart`.
- **`repositories/transport_repository.dart`**:
  - Defines `ITransportRepository` (segregated Passenger read & Super Admin CRUD/versioning methods) and `TransportRepository` (singleton/factory with in-memory cache, local state sync, and automatic offline/empty-DB fallback via `DatabaseSeederService`).
  - **Rule:** UI widgets and feature controllers must not call `FirebaseFirestore.instance` directly; go through `ITransportRepository` / `FirestoreService`.
- **`services/`**:
  - `route_engine.dart` & `route_service.dart`: Pure-Dart routing engine executed in a background isolate (`Isolate.run` in `RouteService.planRoute` -> `RouteEngine.compute`). Computes walking suggestions (`walkingThreshold`, default `500m`), direct routes, and 1-transfer / 2-transfer routes (`transferThreshold`, default `150m`).
  - `firestore_service.dart`: Domain-friendly facade (`BusLine`, `Landmark`, `LandmarkSearchResult`, nearby-line queries) backed by `ITransportRepository`.
  - `maps_service.dart`: Deduplicated `Geolocator` location fetching, Google Directions walking polyline queries (cached), and coordinate helpers.
  - `database_seeder_service.dart`: Builds the Sana'a v1.1 seed dataset (`SanaaSeedDataset`) and seeds Firestore when empty.
  - `local_favorites_service.dart`: `ChangeNotifier` persisting guest favorites strictly in `SharedPreferences` (`mwasalati_favorite_bus_lines`). Zero Firestore writes for end-user favorites.
  - `api_key_service.dart`, `connectivity_service.dart`.
- **`utils/`**:
  - `geo_math.dart`: Pure-Dart Haversine distance (`haversineMeters`) and point-to-segment polyline projection (`calculateLatLngDistanceToPolyline`).
  - `polyline_codec.dart`: Lossless encoded polyline encoding/decoding.
  - `arabic_normalizer.dart`: Arabic text normalization for landmark/route search.
- **`theme/`**:
  - `app_theme.dart`, `app_colors.dart`, `app_tokens.dart`, `app_typography.dart`, `app_motion.dart`, `transit_colors.dart`, `map_styles.dart` (Material 3 light & dark themes, WCAG-checked contrast).
- **`widgets/`**:
  - `main_navigation.dart`: 4-tab lazy `IndexedStack` (`MainTabScope`) for `ابدأ` (`HomeScreen`), `خطط` (`PlanScreen`), `المفضلة` (`FavoritesScreen`), `المزيد` (`MoreScreen`).
  - `map_widget.dart`, `trip_details_widget.dart`, `social_media_button.dart`.
  - `transit/`: `bus_line_card.dart`, `favorite_button.dart`.
  - `ui/`: `app_sheet.dart`, `direction_toggle.dart`, `line_badge.dart`, `map_overlay_card.dart`, `metric_tile.dart`, `skeleton.dart`, `state_views.dart`, `status_pill.dart`.

### Feature Modules (`lib/features/`)
- **`connectivity/`**: `connectivity_screen.dart` (network gate before entering `MainNavigation`).
- **`home/`**: `home_screen.dart`, `state/home_controller.dart`, `state/user_location_notifier.dart` (throttled GPS updates), `map/home_map_layers.dart`, and `widgets/` (`home_map_layer.dart`, `home_status_views.dart`, `maintenance_banner.dart`, `nearby_lines_sheet.dart`, `nearby_sheet_header.dart`, `show_all_lines_chip.dart`).
- **`plan/`**: `plan_screen.dart`, `state/plan_controller.dart`, `state/landmark_search_controller.dart`, `state/plan_map_layers.dart`, and `widgets/` (`category_filter_bar.dart`, `how_it_works.dart`, `landmark_suggestions.dart`, `location_field.dart`, `map_pick_banner.dart`, `plan_error_banner.dart`, `plan_map_layer.dart`, `quick_actions_row.dart`, `route_search_card.dart`, `timeline_step.dart`, `transit_timeline.dart`, `trip_summary_header.dart`).
- **`favorites/`**: `favorites_screen.dart`.
- **`more/`**: `more_screen.dart`, `about_me_screen.dart`, `contact_us_screen.dart`.
- **`admin/`**: `admin_auth_service.dart` (verifies `SUPER_ADMIN` + `ACTIVE` and persists session in `SharedPreferences`), `admin_login_screen.dart`, `admin_dashboard_screen.dart`, `widgets/landmark_editor_dialog.dart`, `widgets/route_direction_editor_dialog.dart`.

---

## Part 4: Firestore Schema v1.1 & Domain Invariants

All models and repository queries must stay aligned with `docs/Mwasalati_Firestore_Architecture_v1.1.md`:

1. **7 Physical Collections (no `audit_logs` in v1.1):**
   - `cities` (Doc ID: `cityId`)
   - `bus_lines` (Doc ID: `lineId`, metadata only — no geometry)
   - `route_directions` (Doc ID: `directionId`, `GO`/`BACK`, `encodedPolyline`, `landmarkIds`, `fare`, `distanceKm`, `estimatedMinutes`)
   - `landmarks` (Doc ID: `landmarkId`, `location` as `GeoPoint`, `category`)
   - `admins` (Doc ID: `uid`, `role: SUPER_ADMIN`, `status`)
   - `settings` (Single Doc ID: `general`, `transferThreshold`, `walkingThreshold`, `maintenanceMessage`, `currentVersionId`, `enabledCities`)
   - `transport_versions` (Doc ID: `versionId`, **at most one** document with `published == true`)
2. **Exact Uppercase Enumerations:**
   - `status`: `ACTIVE`, `ARCHIVED` (soft delete only; never hard-delete transit entities)
   - `direction`: `GO`, `BACK`
   - `category`: `EDUCATION`, `HOSPITAL`, `GOVERNMENT`, `MARKET`, `MALL`, `PARK`, `STATION`, `OTHER`
   - `role`: `SUPER_ADMIN`
3. **Guest User Scope:** End users do not authenticate with Firebase; favorites live exclusively in `SharedPreferences`.

---

## Part 5: Build, Lint & Test Commands

Run from the repository root (`c:\Users\Hashem\Desktop\Semester 10\Mwaslati-final`):

```bash
# Install dependencies
flutter pub get

# Static analysis (must pass with 0 issues)
flutter analyze

# Run full unit & widget test suite
flutter test

# Run a targeted test file
flutter test test/route_engine_parity_test.dart

# Run app (requires .env with GOOGLE_MAPS_API_KEY)
flutter run
```

### Current Test Coverage (`test/`)
- Core & Geo: `test/api_key_test.dart`, `test/connectivity_test.dart`, `test/geo_math_test.dart`, `test/maps_service_test.dart`
- Routing & Repository: `test/route_and_seeder_test.dart`, `test/route_engine_parity_test.dart`
- Theme & Navigation: `test/theme_contrast_test.dart`, `test/main_navigation_test.dart`, `test/widget_test.dart`
- Feature Controllers & Widgets: `test/home/home_controller_test.dart`, `test/plan/landmark_search_controller_test.dart`, `test/plan/plan_controller_test.dart`, `test/plan/transit_timeline_test.dart`, `test/widgets/bus_line_card_test.dart`
