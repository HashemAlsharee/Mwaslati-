# Mwaslati (مواصلاتي) — Luxury UI/UX Redesign & 60fps Performance Master Plan

> **Status:** Approved (2026-11-14). Executing Wave 1 → Wave 4.
> **Baseline (2026-11-10):** `flutter analyze` → *No issues found*; `flutter test` → *26/26 passed*. Flutter 3.32.2 / Dart 3.8.1, `google_maps_flutter` 2.12.3, `provider` 6.x.

---

## 0. Corrections to the brief (found during the audit)

| Brief says | Actual finding |
|---|---|
| `lib/features/navigation/main_navigation.dart` | File is at `lib/core/widgets/main_navigation.dart`. Tab destruction is at **line 33** (`body: _screens[_selectedIndex]`), as stated. |
| `plan_screen.dart` has 26 `setState` | It has **33** `setState` calls (1,677 lines). |
| GPS + search are the main jank sources | The **worst** source is `lib/features/plan/plan_screen.dart:1120-1126`. A `NotificationListener<DraggableScrollableNotification>` calls `setState` **on every frame of a sheet drag**. That rebuilds the entire screen, including `GoogleMap`, at 60–120 Hz. |
| Skills `high-end-visual-design`, `flutter-theming`, `flutter-managing-state`, `flutter-performance`, `flutter-handling-concurrency`, `flutter-animating-apps` | **Not installed.** Intent synthesized from the closest installed equivalents: `impeccable`, `ui-ux-pro-max`, `flutter-expert`, `flutter-animations` and `flutter-apply-architecture-best-practices`. |
| `.agent/skills` | Does not exist. `.claude/skills` holds 8 skills, all **byte-identical** to their `.agents/skills` copies. |
| Cairo weights | All **8** Cairo TTFs exist in `assets/fonts/`, but `pubspec.yaml:115-120` declares only 2 (Regular with no weight, Bold 700). Every `w500/w600` is faux-synthesised. |
| Material 3 | `useMaterial3` is already on by default in Flutter 3.32. The real problem is that the theme uses legacy `primarySwatch` / `primaryColor` with **no `ColorScheme`**, so every M3 component falls back to default purple tones. |

> [!WARNING]
> **Out-of-scope security finding:** `pubspec.yaml:99` bundles `.env` as an asset. That ships the Maps key inside the APK in plain text. Consider a separate hardening task (for example, key restriction in Google Cloud Console). This plan does not change it.

---

## Resolved Design Decisions (Approved)

1. **Palette:** **"Sanaa Night Transit" (Navy `#0B2545` + Amber `#FFC107`)** as detailed in §2.1, including custom `GoogleMap` styles (`kDarkMapStyle` / `kLightMapStyle`).
2. **Glass Overlays:** **Translucent frosted surface (`alpha 0.94`) + 1px border with NO `BackdropFilter` blur** (0 GPU blur cost over the Android map).
3. **Digits:** **Western digits (`25 دقيقة`, `100 ريال`, `3.2 كم`)** with `FontFeature.tabularFigures()` so numerals stay consistent with line codes like `SAN-015`.
4. **Connectivity:** Auto-continue into the app when `connectivityStream` emits `true` (implemented in Wave 4).
5. **Admin Scope:** Full module decomposition (§3.10) in Wave 4, keeping all CRUD/Firestore logic untouched, executed after `Favorites`, `Connectivity`, and `More` are finished and verified.

> [!NOTE]
> **No new packages are required.** Shimmer, debounce, isolates and map styling all use the Flutter SDK or packages already in `pubspec.yaml`. The only `pubspec.yaml` change is declaring the 6 Cairo font files that already exist on disk.

---

## 1. Skill Synthesis Summary

### 1.1 Skills read (all 42 in `.agents/skills` + 8 mirrored in `.claude/skills`)

| Relevance | Skills | Applied to Mwaslati |
|---|---|---|
| **High** | `ui-ux-pro-max`, `impeccable`, `flutter-expert`, `flutter-animations`, `flutter-build-responsive-layout`, `flutter-fix-layout-issues`, `flutter-apply-architecture-best-practices` | Design tokens, motion, performance, state boundaries, layout fixes |
| **Medium** | `accessibility`, `frontend-design`, `flutter-testing`, `flutter-add-widget-test`, `flutter-setup-localization`, `dart-run-static-analysis`, `dart-best-practices`, `dart-add-unit-test`, `dart-use-pattern-matching` | Contrast/targets, anti-template taste, test gates, lint gate |
| **Low / data only** | `firebase-firestore`, `firestore-rules-creation`, `firebase-security-rules-auditor`, `flutter-setup-declarative-routing`, `flutter-add-widget-preview`, `flutter-add-integration-test`, `dart-generate-test-mocks`, `flutter-implement-json-serialization` | Not used for UI. Data contracts stay untouched. |
| **Not applicable** | `design-taste-frontend` (web-only: HTML/React + Node/Chrome gate), `seo`, `bash-defensive-patterns`, `dart-build-cli-app`, `dart-setup-ffi-assets`, `dart-use-ffigen`, `dart-use-doc-examples`, `dart-use-path-package`, `dart-use-primary-constructors`, `dart-write-documentation`, `dart-migrate-to-checks-package`, `dart-collect-coverage`, `dart-resolve-package-conflicts`, `dart-fix-runtime-errors`, `flutter-use-http-package`, `firebase-auth-basics`, `firebase-crashlytics`, `firebase-apk-scanner` | Read; nothing in them applies to this task |

### 1.2 How skill conflicts are resolved (AGENTS.md always wins)

1. **State management:** `flutter-expert` and `ui-ux-pro-max` push Riverpod. AGENTS.md mandates **Provider / ChangeNotifier**, so we use the ChangeNotifier MVVM from `flutter-apply-architecture-best-practices`.
2. **Fonts:** `ui-ux-pro-max` suggests Lexend/Public Sans or Noto Arabic. AGENTS.md mandates **Cairo**.
3. **Glassmorphism:** `impeccable` bans decorative glass, and the `ui-ux-pro-max` *Public Transit* row says "flat, no complex shadows". A `BackdropFilter` over the Android `GoogleMap` platform view is also costly and unreliable. **Resolution:** "frosted" overlays use translucent surfaces (`surface` at alpha 0.94) plus a 1px outline and *no blur*. They look premium and cost no GPU blur passes.
4. **Touch targets:** `accessibility` allows 24px; `ui-ux-pro-max` and `impeccable` require **48dp**. 48dp is used.
5. **Motion:** connectivity uses `Curves.elasticOut` today, which `impeccable` bans. It becomes ease-out-expo.

### 1.3 The Mwaslati Visual & Performance Standard (MVPS)

**Visual rules**
- **V1 Operate mode:** clarity beats expression (`impeccable`). One focal moment per screen: the route reveal on the map.
- **V2 Colour roles only:** no raw `Colors.*` or `Color(0x…)` in feature code (≈300 occurrences today). Everything comes from `ColorScheme` + a `TransitColors` `ThemeExtension`.
- **V3 Contrast:** text ≥ 4.5:1 and icons/borders ≥ 3:1 in **both** themes. Colour is never the only signal: GO/BACK, start/end and transfer each get an icon + label.
- **V4 Spacing:** 4/8dp rhythm (4, 8, 12, 16, 24, 32, 48). **Radii:** chips 8, inputs 12, cards 16, sheets 28.
- **V5 Elevation:** border **or** tonal elevation, never both (`impeccable`). No nested cards and no side-stripe accents thicker than 1px.
- **V6 Line badges:** each `lineCode` badge uses the Firestore `routeColor`, with automatic white or navy text chosen by luminance so the badge is always legible.
- **V7 Numbers:** tabular figures (`FontFeature.tabularFigures()`) with Western digits for fares, distances and minutes. Units are formatted in Arabic (`م`, `كم`, `دقيقة`, `ريال`).
- **V8 RTL:** only `EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`, `BorderRadiusDirectional` and `TextAlign.start/end`. Directional icons mirror. A guard test enforces this (§6).

**Motion rules**
- **M1 Durations:** 120ms press feedback · 200ms state change · 300ms sheet/overlay · 450ms single focal entrance. Exits run at about 70% of the entry duration.
- **M2 Curves:** `Curves.easeOutCubic` / `Cubic(0.16, 1, 0.3, 1)` for entrances and `Curves.easeInCubic` for exits. No bounce or elastic curves.
- **M3 Reduced motion:** when `MediaQuery.maybeDisableAnimationsOf(context)` is true, durations become `Duration.zero`, centralised in `AppMotion`.

**Performance rules**
- **P1** No `setState` that rebuilds a subtree containing `GoogleMap`. Map overlays flow only through a `ValueListenable<MapLayers>`.
- **P2** The map always sits inside a `RepaintBoundary`. Sheets and overlays sit in a separate layer above it.
- **P3** Any CPU-heavy computation that can exceed 4ms (the transfer search) runs in `Isolate.run`.
- **P4** Search input is debounced at 300ms, and filtering runs on precomputed, normalised strings.
- **P5** `const` constructors everywhere. List items are keyed by `lineId` / `landmarkId`, **never by index**.
- **P6** GPS updates are throttled: the UI updates only if the user moved ≥ 10 m **and** at least 2 s have passed.
- **P7** Each favourite heart listens to `LocalFavoritesService` on its own, instead of the whole screen rebuilding.
- **P8** Hidden tabs keep their state (`IndexedStack`) but have tickers paused (`TickerMode(enabled: false)`).

---

## 2. Unified Design System Tokens

### 2.1 Palette: "Sanaa Night Transit" (navy + amber)

Keeps the brand amber `#FFC107` and pairs it with transit navy and slate neutrals from the `ui-ux-pro-max` *Public Transit* data row. Amber is used for **fills with navy text**, never as text on white.

| Role | Light | Dark | Notes / contrast |
|---|---|---|---|
| `primary` | `#0B2545` (navy) | `#FFC107` (amber) | Light: white on navy 15.9:1 · Dark: navy on amber 9.6:1 |
| `onPrimary` | `#FFFFFF` | `#0B1220` | |
| `primaryContainer` | `#DCE6F5` | `#1C2B44` | |
| `onPrimaryContainer` | `#0B2545` | `#DCE6F5` | |
| `secondary` | `#FFC107` (amber) | `#8FB4E8` | Light: amber CTA fill with navy text 9.6:1 |
| `onSecondary` | `#0B1220` | `#0B1220` | |
| `secondaryContainer` | `#FFF1C2` | `#3A2F0B` | Maintenance banner background |
| `onSecondaryContainer` | `#3D2E00` | `#FFE08A` | |
| `tertiary` | `#0E7C66` (emerald, "board here") | `#4FD1B0` | |
| `onTertiary` | `#FFFFFF` | `#062E25` | |
| `error` | `#C62828` | `#FF8A80` | |
| `onError` | `#FFFFFF` | `#3B0806` | |
| `surface` | `#FFFFFF` | `#111827` | |
| `surfaceContainerLowest` | `#FFFFFF` | `#0B1220` | Scaffold (dark) |
| `surfaceContainerLow` | `#F6F8FB` | `#141C2B` | Scaffold (light) / sheets |
| `surfaceContainer` | `#EEF2F7` | `#1A2333` | Inputs, chips |
| `surfaceContainerHigh` | `#E6EBF2` | `#212B3D` | Pressed state |
| `onSurface` | `#0F172A` | `#E8EDF5` | 17.9:1 / 15.2:1 |
| `onSurfaceVariant` | `#475569` | `#9AA7BA` | 7.5:1 / 7.3:1 |
| `outline` | `#64748B` | `#8896AB` | Interactive control border (≥ 3.0:1 vs surface) |
| `outlineVariant` | `#CBD5E1` | `#253043` | Decorative borders & dividers |

`TransitColors` (ThemeExtension, light/dark):

| Token | Light | Dark | Used for |
|---|---|---|---|
| `walk` | `#2563EB` | `#7AA7FF` | Dashed walking polylines + timeline walk steps |
| `transfer` | `#C2410C` | `#FDBA74` | Transfer markers/steps |
| `boardStart` | `#0E7C66` | `#4FD1B0` | Start landmark dot/badge |
| `alightEnd` | `#C62828` | `#FF8A80` | End landmark dot/badge |
| `mapOverlay` | `#FFFFFF` @ 0.94 | `#111827` @ 0.94 | Frosted map cards (no blur) |
| `mapOverlayBorder` | `#CBD5E1` | `#334155` | 1px outline on frosted map cards |
| `lineFallbacks` | `#1976D2, #2E7D32, #C62828, #EF6C00, #6A1B9A` | same | Deterministic fallback colors |
| `shimmerBase/Highlight` | `#E6EBF2 / #F6F8FB` | `#1A2333 / #263247` | Skeletons |

**Dark & Light map styles:** `kDarkMapStyle` JSON (navy water, slate roads, muted POIs) and `kLightMapStyle` JSON (clean POI-reduced transit canvas) are passed to `GoogleMap(style:)` (`google_maps_flutter` 2.12.3).

### 2.2 Typography: Cairo (all 8 weights declared)

All 8 weights (200–900) declared in `pubspec.yaml`.

| M3 role | Size / line height | Weight | Mwaslati usage |
|---|---|---|---|
| `displaySmall` | 32 / 1.25 | 800 | Splash / connectivity title / hero duration |
| `headlineSmall` | 24 / 1.3 | 700 | Screen titles |
| `titleLarge` | 20 / 1.35 | 700 | Sheet titles ("الباصات القريبة") |
| `titleMedium` | 16 / 1.4 | 600 | Card titles (`nameAr`) |
| `titleSmall` | 14 / 1.4 | 600 | Section labels |
| `bodyLarge` | 16 / 1.6 | 400 | Body |
| `bodyMedium` | 14 / 1.6 | 400 | Secondary text |
| `bodySmall` | 12 / 1.5 | 400 | Meta (`onSurfaceVariant`) |
| `labelLarge` | 14 / 1.3 | 600 | Buttons |
| `labelMedium` | 12 / 1.3 | 600 | Chips, badges |
| `labelSmall` | 11 / 1.3 | 700 | Line code mini-badges |

Colours come from `ColorScheme` (`onSurface`), fixing the dark-mode black-on-black bug at `theme_provider.dart:105-106`.

### 2.3 Shape, spacing, elevation, motion tokens (`lib/core/theme/app_tokens.dart`)

- `AppSpace`: `xs = 4`, `sm = 8`, `md = 12`, `lg = 16`, `xl = 24`, `xxl = 32`, `xxxl = 48`
- `AppRadius`: `chip = 8`, `input = 12`, `card = 16`, `sheet = 28`, `pill = 999`
- `AppElevation`: `flat = 0`, `raised = 1`, `overlay = 3`
- `AppDurations`: `press = 120ms`, `state = 200ms`, `sheet = 300ms`, `focal = 450ms`
- `AppCurves`: `enter = Cubic(0.16, 1, 0.3, 1)`, `exit = Curves.easeInCubic`
- `kMapOverlayShadow`: `BoxShadow(color: #0F172A @ 0.12, blurRadius: 16, offset: (0, 4))`

### 2.4 Skeleton / shimmer (no new package)

`lib/core/widgets/ui/skeleton.dart`:
- `Shimmer` uses one shared `AnimationController` (1200ms, repeat) with `ShaderMask` + `LinearGradient`, wrapped in `RepaintBoundary`. Under reduced motion it renders statically at 60% opacity.
- `SkeletonBox`, `BusLineCardSkeleton`, `TimelineSkeleton`, `LandmarkTileSkeleton`.

---

## 3. Screen-by-Screen Redesign & Component Decomposition

### 3.0 New shared component library (`lib/core/widgets/`)

| File | Component | Replaces |
|---|---|---|
| `ui/line_badge.dart` | `LineBadge` with auto-contrast text and `Semantics` | Duplicated lineCode boxes |
| `ui/direction_toggle.dart` | `DirectionToggle` (`SegmentedButton` GO/BACK with icons + labels) | Duplicated GO/BACK buttons |
| `ui/metric_tile.dart` | `MetricTile` with tabular figures | `_buildTripSummaryMetric`, `_buildMetaChip`, `_buildStatBox` |
| `ui/map_overlay_card.dart` | `MapOverlayCard` (alpha 0.94 + 1px border + soft shadow, no blur) | Map overlay banners |
| `ui/app_sheet.dart` | `AppSheet` (handle, 28dp radius, `surfaceContainerLow`, bottom inset) | Hand-rolled sheet wrappers |
| `ui/skeleton.dart` | `Shimmer`, `SkeletonBox`, composed skeletons | Blocking loading overlays |
| `ui/state_views.dart` | `EmptyStateView`, `ErrorStateView` | Inline empty/error boilerplate |
| `ui/status_pill.dart` | `StatusPill(RecordStatus)` → "نشط / مؤرشف" + icon | Admin `_buildStatusBadge` |
| `transit/bus_line_card.dart` | `BusLineCard` shared by Home + Favorites (Wave 2) | Duplicated bus cards |
| `transit/favorite_button.dart` | `FavoriteButton` scoped via `ListenableBuilder` (Wave 2) | Screen-wide favorite rebuilds |

### 3.1 `main_navigation.dart` (navigation shell)
- Lazy `IndexedStack` built via `_visitedTabs`, wrapped in `TickerMode(enabled: i == _selectedIndex)`.
- `MainTabScope` (`InheritedNotifier` / `MainNavigation.maybeSwitchTab`) to allow cross-tab navigation (e.g., Favorites empty state → Home).
- `PopScope`: back button on non-Home tabs returns to Home before closing.
- M3 `NavigationBar` with 4 destinations (`ابدأ`, `خطط`, `المفضل`, `المزيد`).

### 3.2 `theme_provider.dart` + `main.dart`
- `ThemeProvider` delegates `lightTheme` and `darkTheme` to `AppTheme.light` and `AppTheme.dark`, and persists `'system' | 'light' | 'dark'`.
- `main.dart` uses `Selector<ThemeProvider, ThemeMode>` and clamps `MediaQuery.textScaler` to `[0.85, 1.3]`.

### 3.3 Home (`home_screen.dart`) — Wave 2
- `HomeController` + throttled `UserLocationNotifier` (≥ 10 m AND ≥ 2 s) + `HomeMapLayer` (`RepaintBoundary` + `ValueListenableBuilder<MapLayers>`) + `BusLineCard` + `NearbyLinesSheet` (`snap: true`) + skeleton/error sheet views.

### 3.4 Shared map widget (`map_widget.dart`) — Wave 1
- `RepaintBoundary`, optional `ValueListenable<MapLayers>? layers`, `style` from theme brightness (`kDarkMapStyle` / `kLightMapStyle`), and `mapPadding`.

### 3.5 Plan Route (`plan_screen.dart`) — Wave 3
- `PlanController` + `LandmarkSearchController` (300ms debounce, pre-normalised Arabic search) + `DraggableScrollableController` (zero `setState` on drag) + `BusMapWidget` + step-by-step `TransitTimeline` with tabular Western digits.

### 3.6 `trip_details_widget.dart` — Wave 2/3
- Frozen public API (`TripDetailsWidget`, `LandmarkDistanceInfo`, `LandmarkSearchResult`, `LandmarkCategoryUiHelper`).
- Vertical stop rail, semantic `boardStart`/`alightEnd` nodes, collapsible > 8 stops, dark-mode compliant colors.

### 3.7 Favorites (`favorites_screen.dart`) — Wave 4 (First)
- `FavoritesController`, `SliverAppBar.medium`, shared `BusLineCard` keyed by `lineId`, `Dismissible` + heart button with undo snackbar, `EmptyStateView` jumping to Home tab.

### 3.8 Connectivity (`connectivity_screen.dart`) — Wave 4 (First)
- Brand splash on `surface`, 450ms focal entrance (`AppCurves.enter`), thin `LinearProgressIndicator`, `ErrorStateView`, and auto-continue via `connectivityStream`.

### 3.9 More tab, About, Contact, Admin Login — Wave 4 (First)
- Grouped M3 sections, RTL `chevron_left`, 3-way `SegmentedButton` (`فاتح / داكن / تلقائي`), and token pass across secondary screens.

### 3.10 Admin Dashboard (`admin_dashboard_screen.dart`) — Wave 4 (After Favorites/Connectivity/More)
- Full module decomposition into `AdminDashboardController`, 7 `modules/*`, `admin_nav.dart` (`NavigationRail` ≥ 800dp / `NavigationDrawer` < 800dp), `maxWidth: 1200`, `StatusPill`, logical RTL paddings, all CRUD/seeder/versioning logic untouched.

---

## 4. Zero-Lag (60fps) Engineering Architecture

- **Layer isolation:** `BusMapWidget` sits inside a `RepaintBoundary` fed solely by `ValueListenable<MapLayers>`.
- **Scoped state:** `Selector` / `ValueListenableBuilder` replaces coarse `setState` calls.
- **Background Isolate:** `GeoMath.haversineMeters` (bit-identical to `GeolocatorPlatform.distanceBetween`) + `RouteEngine.compute` inside `Isolate.run` keep route searches off the UI thread.
- **Debounced search:** 300ms `Timer` + pre-normalised Arabic strings.

---

## 5. Four-Wave Execution Schedule

- **Wave 1**: Design System (`AppColors`, `AppTypography`, `AppTheme`, `TransitColors`), Cairo 8 weights, `MainNavigation` lazy `IndexedStack`, `RouteEngine` `Isolate.run` + Golden Parity Test, `BusMapWidget` `RepaintBoundary`, shared UI primitives.
- **Wave 2**: `HomeScreen` luxury redesign + `HomeController` + throttled GPS + `BusLineCard` + `FavoriteButton`.
- **Wave 3**: `PlanScreen` & `TripDetailsWidget` redesign + 300ms debounced search + step-by-step `TransitTimeline` + `DraggableScrollableController`.
- **Wave 4**: `FavoritesScreen`, `ConnectivityScreen` (with `connectivityStream` auto-continue), `MoreScreen` (with 3-way theme mode), then `AdminDashboard` full module decomposition + `rtl_guard_test.dart` + dark-mode smoke tests.

---

## 6. Verification Plan

After every wave:
```powershell
flutter analyze
flutter test
```
Both must pass with zero issues/warnings and 100% test pass rate.
