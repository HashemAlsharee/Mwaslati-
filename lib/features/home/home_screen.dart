import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import '../../core/models/models.dart';
import '../../core/widgets/map_widget.dart';
import '../../core/widgets/trip_details_widget.dart';
import '../../core/services/maps_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/local_favorites_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  List<BusLine> busLinesList = [];
  Position? userLocation;
  SettingsModel? systemSettings;
  bool isMaintenanceBannerDismissed = false;
  bool isLoading = true;
  String? errorMessage;
  Set<Marker> busMarkers = {};
  Set<Polyline> busPolylines = {};
  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionSubscription;
  bool _isDisposed = false;

  int? expandedIndex;
  String? focusedLineId;
  Map<int, String> selectedDirection = {};

  @override
  void initState() {
    super.initState();
    LocalFavoritesService.instance.addListener(_onFavoritesChanged);
    _initializeLocationAndData();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _positionSubscription?.cancel();
    LocalFavoritesService.instance.removeListener(_onFavoritesChanged);
    _mapController?.dispose();
    super.dispose();
  }

  void _onFavoritesChanged() {
    if (!mounted || _isDisposed) return;
    setState(() {});
  }

  void _startLiveLocationStream() {
    _positionSubscription?.cancel();
    _positionSubscription = MapsService.getPositionStream().listen(
      (Position newPosition) {
        if (!mounted || _isDisposed) return;
        setState(() {
          userLocation = newPosition;
          // Update user marker on map in real time
          busMarkers.removeWhere(
            (m) => m.markerId.value == 'origin_user',
          );
          busMarkers.add(
            Marker(
              markerId: const MarkerId('origin_user'),
              position: LatLng(newPosition.latitude, newPosition.longitude),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueBlue,
              ),
              infoWindow: const InfoWindow(title: 'موقعك الحالي'),
            ),
          );
        });
      },
      onError: (Object e) {
        debugPrint('Live location stream error: $e');
      },
    );
  }

  Future<void> _initializeLocationAndData() async {
    if (!mounted || _isDisposed) return;
    setState(() {
      errorMessage = null;
      isLoading = true;
    });

    try {
      await LocalFavoritesService.instance.init();
      final SettingsModel settings = await FirestoreService.getSettings();
      if (mounted && !_isDisposed) {
        setState(() {
          systemSettings = settings;
        });
      }

      final Position? position =
          await MapsService.getCurrentLocation(forceFresh: true);

      if (position == null) {
        if (!mounted || _isDisposed) return;
        setState(() {
          isLoading = false;
          errorMessage = "عذرًا، فشل تحديد موقعك الحالي.";
        });
        return;
      }

      if (!mounted || _isDisposed) return;
      setState(() {
        userLocation = position;
      });

      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(position.latitude, position.longitude),
          15.5,
        ),
      );
      _startLiveLocationStream();

      await FirestoreService.testConnection();
      final List<BusLine> nearbyBusLines =
          await FirestoreService.getNearbyBusLines(
        position,
        threshold: settings.walkingThreshold.toDouble(),
      );

      if (nearbyBusLines.isEmpty) {
        if (!mounted || _isDisposed) return;
        setState(() {
          isLoading = false;
          errorMessage = "للأسف لا توجد باصات بالقرب منك.";
        });
        return;
      }

      _createBusLineMarkersAndPolylines(nearbyBusLines);

      if (!mounted || _isDisposed) return;
      setState(() {
        busLinesList = nearbyBusLines;
        focusedLineId = null;
        isLoading = false;
      });
    } catch (e) {
      try {
        FirebaseCrashlytics.instance.recordError(
          e,
          StackTrace.current,
          reason: 'Error in _initializeLocationAndData',
        );
      } catch (_) {
        debugPrint('Error in _initializeLocationAndData: $e');
      }
      if (!mounted || _isDisposed) return;
      setState(() {
        isLoading = false;
        errorMessage = "حدث خطأ أثناء تحميل البيانات";
      });
    }
  }

  void _createBusLineMarkersAndPolylines(List<BusLine> busLines) {
    busMarkers.clear();
    busPolylines.clear();

    if (userLocation != null) {
      busMarkers.add(
        Marker(
          markerId: const MarkerId('origin_user'),
          position: LatLng(userLocation!.latitude, userLocation!.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueBlue,
          ),
          infoWindow: const InfoWindow(title: 'موقعك الحالي'),
        ),
      );
    }

    for (int i = 0; i < busLines.length; i++) {
      final BusLine busLine = busLines[i];
      final Color lineColor = _getBusLineColor(busLine, i);

      if (busLine.polyline.isNotEmpty) {
        busPolylines.add(
          Polyline(
            polylineId: PolylineId('bus_line_${busLine.lineId}'),
            points: busLine.polyline,
            color: lineColor,
            width: 4,
          ),
        );
      }

      _addDirectionLandmarkMarkers(
        landmarks: busLine.landmarkModelsForDirection('go'),
        routeDirection: busLine.directionModelFor('go'),
        prefix: 'go_${busLine.lineId}',
        busLineIndex: i,
        lineCode: busLine.lineCode,
      );
    }
  }

  void _addDirectionLandmarkMarkers({
    required List<LandmarkModel> landmarks,
    required RouteDirectionModel? routeDirection,
    required String prefix,
    required int busLineIndex,
    required String lineCode,
    bool highlightStartEnd = false,
  }) {
    final String? startId = routeDirection?.startLandmarkId;
    final String? endId = routeDirection?.endLandmarkId;

    for (int i = 0; i < landmarks.length; i++) {
      final LandmarkModel landmark = landmarks[i];
      final bool isStart = (startId != null && landmark.landmarkId == startId) ||
          (startId == null && i == 0);
      final bool isEnd = (endId != null && landmark.landmarkId == endId) ||
          (endId == null && i == landmarks.length - 1 && landmarks.length > 1);

      BitmapDescriptor markerIcon;
      String snippetText;

      if (highlightStartEnd && isStart) {
        markerIcon =
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
        snippetText = 'محطة البداية ($lineCode)';
      } else if (highlightStartEnd && isEnd) {
        markerIcon =
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);
        snippetText = 'محطة النهاية ($lineCode)';
      } else {
        markerIcon = _getBusLineMarkerColor(busLineIndex);
        snippetText = isStart
            ? 'محطة البداية ($lineCode)'
            : isEnd
                ? 'محطة النهاية ($lineCode)'
                : 'محطة حافلة ($lineCode)';
      }

      busMarkers.add(
        Marker(
          markerId: MarkerId('${prefix}_${landmark.landmarkId}_$i'),
          position: landmark.latLng,
          infoWindow: InfoWindow(
            title: landmark.nameAr,
            snippet: snippetText,
          ),
          icon: markerIcon,
        ),
      );
    }
  }

  Color _getBusLineColor(BusLine busLine, int index) {
    final List<Color> fallbackColors = [
      Colors.red,
      Colors.green,
      Colors.blue,
      Colors.orange,
      Colors.purple,
    ];
    return MapsService.parseHexColor(
      busLine.routeColor,
      fallback: fallbackColors[index % fallbackColors.length],
    );
  }

  BitmapDescriptor _getBusLineMarkerColor(int index) {
    final List<double> hues = [
      BitmapDescriptor.hueAzure,
      BitmapDescriptor.hueViolet,
      BitmapDescriptor.hueOrange,
      BitmapDescriptor.hueCyan,
      BitmapDescriptor.hueRose,
    ];
    return BitmapDescriptor.defaultMarkerWithHue(hues[index % hues.length]);
  }

  Future<void> toggleFavorite(int index) async {
    if (!mounted || _isDisposed) return;
    final BusLine busLine = busLinesList[index];
    await LocalFavoritesService.instance.toggleFavorite(
      busLine.lineId,
      lineCode: busLine.lineCode,
    );
  }

  /// Displays a specific [busLine] and its selected [direction] (`go` or `back`)
  /// on the map:
  /// 1. Draws the route's `decodedPolyline` in `routeColor`.
  /// 2. Adds markers for all ordered `LandmarkModel`s (`landmarkIds[]`),
  ///    highlighting `startLandmarkId` (Green) and `endLandmarkId` (Red).
  /// 3. Draws the walking directions polyline from the user's current position
  ///    to the nearest boarding point on that direction's polyline.
  Future<void> _showDirectionsOnMap(
    BusLine busLine, {
    String? direction,
    int busLineIndex = 0,
  }) async {
    final String activeDirection = (direction ?? 'go').toLowerCase();
    final List<LatLng> routePolyline =
        busLine.polylineForDirection(activeDirection);
    if (userLocation == null || routePolyline.isEmpty) return;

    final Color lineColor = _getBusLineColor(busLine, busLineIndex);
    final RouteDirectionModel? dirModel =
        busLine.directionModelFor(activeDirection);
    final List<LandmarkModel> dirLandmarks =
        busLine.landmarkModelsForDirection(activeDirection);

    final LatLng userLatLng =
        LatLng(userLocation!.latitude, userLocation!.longitude);

    try {
      final WalkingRouteToLineResult walkingResult =
          await MapsService.getWalkingRouteToBusLine(userLatLng, routePolyline);
      final LatLng boardingPoint = walkingResult.boardingPoint;
      final List<LatLng> walkingPolyline =
          walkingResult.walkingPolyline.isNotEmpty
              ? walkingResult.walkingPolyline
              : <LatLng>[userLatLng, boardingPoint];

      if (!mounted || _isDisposed) return;
      setState(() {
        focusedLineId = busLine.lineId;
        busPolylines = {
          Polyline(
            polylineId:
                PolylineId('route_${busLine.lineId}_$activeDirection'),
            points: routePolyline,
            color: lineColor,
            width: 5,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
          Polyline(
            polylineId: const PolylineId('walking_directions'),
            points: walkingPolyline,
            color: Colors.blueAccent,
            width: 5,
            geodesic: true,
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            patterns: [PatternItem.dash(14), PatternItem.gap(8)],
          ),
        };

        busMarkers = {
          Marker(
            markerId: const MarkerId('origin_user'),
            position: userLatLng,
            icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueBlue),
            infoWindow: const InfoWindow(title: 'موقعك الحالي'),
          ),
          Marker(
            markerId: const MarkerId('boarding_point'),
            position: boardingPoint,
            icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueYellow),
            infoWindow: InfoWindow(
              title: 'أقرب نقطة صعود (${busLine.lineCode})',
              snippet: dirModel?.displayNameAr ?? busLine.nameAr,
            ),
          ),
        };

        _addDirectionLandmarkMarkers(
          landmarks: dirLandmarks,
          routeDirection: dirModel,
          prefix: '${activeDirection}_${busLine.lineId}',
          busLineIndex: busLineIndex,
          lineCode: busLine.lineCode,
          highlightStartEnd: true,
        );
      });

      final List<LatLng> allPoints = <LatLng>[
        ...routePolyline,
        ...walkingPolyline,
      ];
      if (_mapController != null && allPoints.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 250));
        try {
          final LatLngBounds bounds =
              MapsService.boundsFromLatLngList(allPoints);
          await _mapController!.animateCamera(
            CameraUpdate.newLatLngBounds(bounds, 60),
          );
        } catch (e) {
          debugPrint('Camera bounds animation failed: $e');
          await _mapController!.animateCamera(
            CameraUpdate.newLatLng(boardingPoint),
          );
        }
      }
    } catch (e) {
      try {
        FirebaseCrashlytics.instance.recordError(
          e,
          StackTrace.current,
          reason: 'Directions API error',
        );
      } catch (_) {
        debugPrint('Directions API error: $e');
      }
      if (mounted && !_isDisposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر جلب الاتجاهات')),
        );
      }
    }
  }

  void _resetAllNearbyLinesOnMap() {
    if (!mounted || _isDisposed) return;
    setState(() {
      focusedLineId = null;
      _createBusLineMarkersAndPolylines(busLinesList);
    });
  }

  @override
  Widget build(BuildContext context) {
    final String maintenanceMsg =
        systemSettings?.maintenanceMessage.trim() ?? '';
    final bool showMaintenanceBanner =
        maintenanceMsg.isNotEmpty && !isMaintenanceBannerDismissed;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Stack(
          children: [
            BusMapWidget(
              markers: busMarkers,
              polylines: busPolylines,
              userLocation: userLocation,
              onMapCreated: (controller) {
                _mapController = controller;
              },
            ),
            if (showMaintenanceBanner)
              Positioned(
                top: MediaQuery.of(context).padding.top + 10,
                left: 16,
                right: 16,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  color: const Color(0xFFFFF8E1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFFC107)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.campaign_rounded,
                          color: Color(0xFFF57C00),
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            maintenanceMsg,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            size: 18,
                            color: Colors.black54,
                          ),
                          onPressed: () {
                            setState(() {
                              isMaintenanceBannerDismissed = true;
                            });
                          },
                          tooltip: 'إغلاق التنبيه',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (focusedLineId != null && !isLoading)
              Positioned(
                top: MediaQuery.of(context).padding.top +
                    (showMaintenanceBanner ? 74 : 14),
                left: 16,
                child: FloatingActionButton.extended(
                  heroTag: 'reset_all_lines_btn',
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87,
                  elevation: 3,
                  onPressed: _resetAllNearbyLinesOnMap,
                  icon: const Icon(Icons.layers_clear, size: 18),
                  label: const Text(
                    'عرض كل الخطوط',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
            if (isLoading)
              Container(
                color: Colors.black.withValues(alpha: 0.5),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFFFC107)),
                  ),
                ),
              ),
            if (errorMessage != null && !isLoading)
              Container(
                color: Colors.black.withValues(alpha: 0.5),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.all(20),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 50,
                              color: Colors.red,
                            ),
                            IconButton(
                              onPressed: () {
                                if (!mounted || _isDisposed) return;
                                setState(() {
                                  errorMessage = null;
                                });
                              },
                              icon: const Icon(Icons.close, color: Colors.grey),
                              tooltip: 'إغلاق',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.black87,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            Expanded(
                              child: Semantics(
                                label: 'إعادة المحاولة',
                                hint: 'إعادة تحميل البيانات والمحاولة مرة أخرى',
                                child: ElevatedButton(
                                  onPressed: _initializeLocationAndData,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFFC107),
                                    foregroundColor: Colors.black,
                                  ),
                                  child: const Text('إعادة المحاولة'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Semantics(
                                label: 'إغلاق',
                                hint: 'إغلاق رسالة الخطأ',
                                child: ElevatedButton(
                                  onPressed: () {
                                    if (!mounted || _isDisposed) return;
                                    setState(() {
                                      errorMessage = null;
                                    });
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.grey[300],
                                    foregroundColor: Colors.black,
                                  ),
                                  child: const Text('إغلاق'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (!isLoading && errorMessage == null)
              DraggableScrollableSheet(
                initialChildSize: 0.28,
                minChildSize: 0.18,
                maxChildSize: 0.85,
                builder: (context, scrollController) {
                  return Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'الباصات القريبة',
                                style: TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              if (systemSettings != null)
                                Text(
                                  'نطاق المشي: ${systemSettings!.walkingThreshold} م',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: ListView.builder(
                            controller: scrollController,
                            itemCount: busLinesList.length,
                            itemBuilder: (context, index) {
                              final BusLine busLine = busLinesList[index];
                              final bool isExpanded = expandedIndex == index;
                              final bool isFavorite =
                                  LocalFavoritesService.instance.isFavorite(
                                busLine.lineId,
                                lineCode: busLine.lineCode,
                              );
                              final String direction =
                                  selectedDirection[index] ?? 'go';
                              final Color color =
                                  _getBusLineColor(busLine, index);
                              final RouteDirectionModel? activeDirModel =
                                  busLine.directionModelFor(direction);

                              return Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: Column(
                                  children: [
                                    Material(
                                      elevation: 2,
                                      borderRadius: BorderRadius.circular(18),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: focusedLineId ==
                                                    busLine.lineId
                                                ? color
                                                : color.withValues(alpha: 0.25),
                                            width:
                                                focusedLineId == busLine.lineId
                                                    ? 2
                                                    : 1,
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                              child: Row(
                                                children: [
                                                  Semantics(
                                                    label: isFavorite
                                                        ? 'إزالة من المفضلة'
                                                        : 'إضافة إلى المفضلة',
                                                    hint:
                                                        'إضافة أو إزالة خط الباص من قائمة المفضلة',
                                                    child: IconButton(
                                                      icon: Icon(
                                                        isFavorite
                                                            ? Icons.favorite
                                                            : Icons
                                                                .favorite_border,
                                                        color: color,
                                                        size: 30,
                                                      ),
                                                      onPressed: () =>
                                                          toggleFavorite(index),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          busLine.nameAr,
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.black,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 18,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                        if (activeDirModel !=
                                                            null)
                                                          Text(
                                                            '${activeDirModel.fare.amount} ${activeDirModel.fare.currency == 'YER' ? 'ريال' : activeDirModel.fare.currency} • ${activeDirModel.estimatedMinutes} دقيقة',
                                                            style: TextStyle(
                                                              color: Colors
                                                                  .grey[600],
                                                              fontSize: 12,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 16,
                                                      vertical: 8,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: color,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        10,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      busLine.lineCode,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 20,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              child: SizedBox(
                                                width: double.infinity,
                                                child: Semantics(
                                                  label: 'عرض في الخريطة',
                                                  hint:
                                                      'عرض مسار الخط واتجاه المشي على الخريطة',
                                                  child: ElevatedButton.icon(
                                                    icon: const Icon(Icons.map),
                                                    label: const Text(
                                                      'عرض في الخريطة',
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      backgroundColor: color,
                                                      foregroundColor:
                                                          Colors.white,
                                                      elevation: 0,
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(10),
                                                      ),
                                                    ),
                                                    onPressed: () =>
                                                        _showDirectionsOnMap(
                                                      busLine,
                                                      direction: direction,
                                                      busLineIndex: index,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 6,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Semantics(
                                                      label: 'اتجاه الذهاب',
                                                      hint:
                                                          'عرض محطات ومسار خط الباص في اتجاه الذهاب',
                                                      child: ElevatedButton(
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              direction == 'go'
                                                                  ? color
                                                                  : Colors
                                                                      .white,
                                                          foregroundColor:
                                                              direction == 'go'
                                                                  ? Colors.white
                                                                  : color,
                                                          elevation: 0,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              10,
                                                            ),
                                                            side: BorderSide(
                                                              color: color,
                                                            ),
                                                          ),
                                                        ),
                                                        onPressed: () {
                                                          if (!mounted ||
                                                              _isDisposed) {
                                                            return;
                                                          }
                                                          setState(() {
                                                            expandedIndex =
                                                                index;
                                                            selectedDirection[
                                                                index] = 'go';
                                                          });
                                                          if (focusedLineId ==
                                                              busLine.lineId) {
                                                            _showDirectionsOnMap(
                                                              busLine,
                                                              direction: 'go',
                                                              busLineIndex:
                                                                  index,
                                                            );
                                                          }
                                                        },
                                                        child: const Text(
                                                          'ذهاب',
                                                          style: TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Semantics(
                                                      label: 'اتجاه العودة',
                                                      hint:
                                                          'عرض محطات ومسار خط الباص في اتجاه العودة',
                                                      child: ElevatedButton(
                                                        style: ElevatedButton
                                                            .styleFrom(
                                                          backgroundColor:
                                                              direction ==
                                                                      'back'
                                                                  ? color
                                                                  : Colors
                                                                      .white,
                                                          foregroundColor:
                                                              direction ==
                                                                      'back'
                                                                  ? Colors.white
                                                                  : color,
                                                          elevation: 0,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              10,
                                                            ),
                                                            side: BorderSide(
                                                              color: color,
                                                            ),
                                                          ),
                                                        ),
                                                        onPressed: () {
                                                          if (!mounted ||
                                                              _isDisposed) {
                                                            return;
                                                          }
                                                          setState(() {
                                                            expandedIndex =
                                                                index;
                                                            selectedDirection[
                                                                index] = 'back';
                                                          });
                                                          if (focusedLineId ==
                                                              busLine.lineId) {
                                                            _showDirectionsOnMap(
                                                              busLine,
                                                              direction: 'back',
                                                              busLineIndex:
                                                                  index,
                                                            );
                                                          }
                                                        },
                                                        child: const Text(
                                                          'عودة',
                                                          style: TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (isExpanded)
                                      TripDetailsWidget(
                                        landmarks: FirestoreService
                                            .getLandmarksWithDistances(
                                          busLine,
                                          direction,
                                          userLocation,
                                        ),
                                        routeDirection: activeDirModel,
                                        color: color,
                                        onLandmarkTap: (landmark) {
                                          _mapController?.animateCamera(
                                            CameraUpdate.newLatLngZoom(
                                              landmark.latLng,
                                              16,
                                            ),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
