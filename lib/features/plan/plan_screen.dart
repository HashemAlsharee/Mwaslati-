import 'package:flutter/material.dart';
import 'dart:async';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/models/models.dart';
import '../../core/services/route_service.dart';
import '../../core/services/maps_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/widgets/trip_details_widget.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

enum _ActiveSearchField { none, from, to }

class _PlanScreenState extends State<PlanScreen> {
  final TextEditingController fromController = TextEditingController();
  final TextEditingController toController = TextEditingController();
  final FocusNode _fromFocusNode = FocusNode();
  final FocusNode _toFocusNode = FocusNode();

  double _sheetExtent = 0.52;
  bool _loadingLocation = true;
  bool _loadingRoute = false;
  bool _isSelectingLocation = false;
  bool _selectingForFromField = false;

  Position? _currentPosition;
  LatLng? _startLocation;
  LatLng? _endLocation;
  RouteResult? _routeResult;
  String _errorMessage = '';
  Set<Polyline> _routePolylines = {};
  Set<Marker> _routeMarkers = {};
  GoogleMapController? _mapController;

  // Landmark search & autocomplete state
  _ActiveSearchField _activeSearchField = _ActiveSearchField.none;
  LandmarkCategory? _selectedCategoryFilter;
  List<LandmarkSearchResult> _allLandmarkResults = [];
  List<LandmarkSearchResult> _filteredLandmarkResults = [];

  @override
  void initState() {
    super.initState();
    _fromFocusNode.addListener(_handleFocusChange);
    _toFocusNode.addListener(_handleFocusChange);
    _loadInitialLandmarks();
    _detectCurrentLocation();
  }

  void _handleFocusChange() {
    if (!mounted) return;
    if (_fromFocusNode.hasFocus) {
      setState(() {
        _activeSearchField = _ActiveSearchField.from;
      });
      _filterLandmarks(fromController.text);
    } else if (_toFocusNode.hasFocus) {
      setState(() {
        _activeSearchField = _ActiveSearchField.to;
      });
      _filterLandmarks(toController.text);
    }
  }

  Future<void> _loadInitialLandmarks() async {
    try {
      final List<LandmarkSearchResult> results =
          await FirestoreService.searchLandmarks();
      if (!mounted) return;
      setState(() {
        _allLandmarkResults = results;
        _filteredLandmarkResults = results;
      });
    } catch (e) {
      debugPrint('Error loading landmarks for autocomplete: $e');
    }
  }

  void _filterLandmarks(String query) {
    final String normalized = query.trim().toLowerCase();
    // Ignore default placeholder text when filtering
    final String effectiveQuery = (normalized == 'موقعي الحالي' ||
            normalized.startsWith('موقعي الحالي (') ||
            normalized == 'موقع مختار من الخريطة')
        ? ''
        : normalized;

    setState(() {
      _filteredLandmarkResults = _allLandmarkResults.where((item) {
        final LandmarkModel lm = item.landmark;
        if (_selectedCategoryFilter != null &&
            lm.category != _selectedCategoryFilter) {
          return false;
        }
        if (effectiveQuery.isEmpty) return true;
        final String categoryAr =
            LandmarkCategoryUiHelper.labelAr(lm.category).toLowerCase();
        return lm.nameAr.toLowerCase().contains(effectiveQuery) ||
            lm.nameEn.toLowerCase().contains(effectiveQuery) ||
            categoryAr.contains(effectiveQuery);
      }).toList();
    });
  }

  void _selectLandmarkResult(LandmarkSearchResult item) {
    final LandmarkModel lm = item.landmark;
    setState(() {
      if (_activeSearchField == _ActiveSearchField.from) {
        _startLocation = lm.latLng;
        fromController.text = lm.nameAr;
      } else {
        _endLocation = lm.latLng;
        toController.text = lm.nameAr;
      }
      _activeSearchField = _ActiveSearchField.none;
      _errorMessage = '';
    });

    FocusScope.of(context).unfocus();

    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(lm.latLng, 15),
    );
  }

  Future<void> _detectCurrentLocation() async {
    setState(() {
      _loadingLocation = true;
      _errorMessage = '';
    });

    try {
      final Position? position = await RouteService.getUserLocation();

      if (position != null && mounted) {
        _currentPosition = position;
        _startLocation = LatLng(position.latitude, position.longitude);

        final List<BusLine> nearbyLines =
            await RouteService.findNearbyBusLines(_startLocation!);
        String locationName = 'موقعي الحالي';

        if (nearbyLines.isNotEmpty) {
          final LatLng closestPoint = RouteService.findClosestPointOnPolyline(
            _startLocation!,
            nearbyLines.first.polyline,
          );

          final Landmark nearestLandmark = RouteService.findNearestLandmark(
            closestPoint,
            nearbyLines.first.landmarksGo,
          );

          if (nearestLandmark.name.isNotEmpty) {
            locationName = 'موقعي الحالي (${nearestLandmark.name})';
          }
        }

        if (!mounted) return;
        setState(() {
          fromController.text = locationName;
          _loadingLocation = false;

          if (_mapController != null) {
            _mapController!.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: _startLocation!,
                  zoom: 15,
                ),
              ),
            );
          }
        });
      } else {
        if (!mounted) return;
        setState(() {
          _loadingLocation = false;
          _errorMessage = 'لم يتم العثور على الموقع الحالي';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingLocation = false;
          _errorMessage = 'حدث خطأ أثناء تحديد الموقع';
        });
      }
    }
  }

  @override
  void dispose() {
    _fromFocusNode.removeListener(_handleFocusChange);
    _toFocusNode.removeListener(_handleFocusChange);
    _fromFocusNode.dispose();
    _toFocusNode.dispose();
    fromController.dispose();
    toController.dispose();
    super.dispose();
  }

  void swapFields() {
    setState(() {
      final String tempText = fromController.text;
      fromController.text = toController.text;
      toController.text = tempText;

      final LatLng? tempLoc = _startLocation;
      _startLocation = _endLocation;
      _endLocation = tempLoc;
    });
  }

  void useMyLocation() {
    if (_currentPosition != null) {
      setState(() {
        _startLocation =
            LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
        fromController.text = 'موقعي الحالي';
        _activeSearchField = _ActiveSearchField.none;
      });
      FocusScope.of(context).unfocus();
    } else {
      _detectCurrentLocation();
    }
  }

  void openMapOverlay({bool forFromField = false}) {
    FocusScope.of(context).unfocus();
    setState(() {
      _isSelectingLocation = true;
      _selectingForFromField = forFromField;
      _activeSearchField = _ActiveSearchField.none;
      _sheetExtent = 0.12;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          forFromField
              ? 'انقر على الخريطة لاختيار نقطة الانطلاق'
              : 'انقر على الخريطة لاختيار الوجهة',
        ),
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.blue,
      ),
    );
  }

  void _onMapTap(LatLng location) {
    if (_isSelectingLocation) {
      _selectLocationFromMap(location);
    } else if (_activeSearchField != _ActiveSearchField.none) {
      FocusScope.of(context).unfocus();
      setState(() {
        _activeSearchField = _ActiveSearchField.none;
      });
    }
  }

  void _selectLocationFromMap(LatLng location) {
    try {
      String locationName = 'موقع مختار من الخريطة';
      if (_allLandmarkResults.isNotEmpty) {
        final List<Landmark> domainLandmarks = _allLandmarkResults
            .map((r) => Landmark.fromModel(r.landmark))
            .toList();
        final Landmark nearest =
            RouteService.findNearestLandmark(location, domainLandmarks);
        final double dist = MapsService.calculateDistance(
          location.latitude,
          location.longitude,
          nearest.location.latitude,
          nearest.location.longitude,
        );
        if (dist <= 350 && nearest.nameAr.isNotEmpty) {
          locationName = 'قرب ${nearest.nameAr}';
        }
      }

      setState(() {
        if (_selectingForFromField) {
          _startLocation = location;
          fromController.text = locationName;
        } else {
          _endLocation = location;
          toController.text = locationName;
        }
        _isSelectingLocation = false;
        _sheetExtent = 0.52;

        _routeResult = null;
        _routePolylines = {};
        _routeMarkers = {};
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم اختيار الموقع بنجاح'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() {
        _isSelectingLocation = false;
        _sheetExtent = 0.52;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حدث خطأ أثناء اختيار الموقع'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _cancelLocationSelection() {
    setState(() {
      _isSelectingLocation = false;
      _sheetExtent = 0.52;
    });
  }

  /// Attempt to resolve typed landmark names if the user typed a name without tapping a suggestion
  void _resolveTypedLocationsIfNeeded() {
    if (_startLocation == null && fromController.text.trim().isNotEmpty) {
      final String q = fromController.text.trim().toLowerCase();
      for (final item in _allLandmarkResults) {
        if (item.landmark.nameAr.toLowerCase().contains(q) ||
            item.landmark.nameEn.toLowerCase().contains(q)) {
          _startLocation = item.landmark.latLng;
          break;
        }
      }
    }
    if (_endLocation == null && toController.text.trim().isNotEmpty) {
      final String q = toController.text.trim().toLowerCase();
      for (final item in _allLandmarkResults) {
        if (item.landmark.nameAr.toLowerCase().contains(q) ||
            item.landmark.nameEn.toLowerCase().contains(q)) {
          _endLocation = item.landmark.latLng;
          break;
        }
      }
    }
  }

  /// Plan a route from start to destination
  Future<void> _planRoute() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _activeSearchField = _ActiveSearchField.none;
    });

    _resolveTypedLocationsIfNeeded();

    if (_startLocation == null) {
      setState(() {
        _errorMessage = 'الرجاء تحديد موقع البداية';
      });
      return;
    }

    if (_endLocation == null) {
      setState(() {
        _errorMessage = 'الرجاء تحديد الوجهة من المعالم أو الخريطة';
      });
      return;
    }

    setState(() {
      _loadingRoute = true;
      _errorMessage = '';
      _routeResult = null;
      _routePolylines = {};
      _routeMarkers = {};
    });

    try {
      final RouteResult result =
          await RouteService.planRoute(_startLocation!, _endLocation!);

      if (result.status == 'success' || result.status == 'walking') {
        final Set<Polyline> polylines = {};
        final Set<Marker> markers = {};

        markers.add(
          Marker(
            markerId: const MarkerId('start_origin'),
            position: _startLocation!,
            icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueGreen),
            infoWindow: InfoWindow(
              title: 'نقطة الانطلاق',
              snippet: fromController.text,
            ),
          ),
        );

        markers.add(
          Marker(
            markerId: const MarkerId('end_destination'),
            position: _endLocation!,
            icon:
                BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
            infoWindow: InfoWindow(
              title: 'الوجهة النهائية',
              snippet: toController.text,
            ),
          ),
        );

        if (result.status == 'walking') {
          final List<LatLng> walkingOnlyPoints =
              await MapsService.getDirectionsPolyline(
            _startLocation!,
            _endLocation!,
          );
          polylines.add(
            Polyline(
              polylineId: const PolylineId('walking_only'),
              points: walkingOnlyPoints.isNotEmpty
                  ? walkingOnlyPoints
                  : <LatLng>[_startLocation!, _endLocation!],
              color: Colors.orange,
              width: 5,
              geodesic: true,
              jointType: JointType.round,
              startCap: Cap.roundCap,
              endCap: Cap.roundCap,
              patterns: [PatternItem.dash(14), PatternItem.gap(8)],
            ),
          );
        } else {
          // Walking segment from origin to first boarding point
          if (result.segments.isNotEmpty) {
            final LatLng firstBoarding = result.segments.first.startPoint;
            if (MapsService.calculateDistance(
                  _startLocation!.latitude,
                  _startLocation!.longitude,
                  firstBoarding.latitude,
                  firstBoarding.longitude,
                ) >
                10) {
              final List<LatLng> walkToBoardingPoints =
                  await MapsService.getDirectionsPolyline(
                _startLocation!,
                firstBoarding,
              );
              polylines.add(
                Polyline(
                  polylineId: const PolylineId('walk_to_first_boarding'),
                  points: walkToBoardingPoints.isNotEmpty
                      ? walkToBoardingPoints
                      : <LatLng>[_startLocation!, firstBoarding],
                  color: Colors.blueAccent,
                  width: 5,
                  geodesic: true,
                  jointType: JointType.round,
                  startCap: Cap.roundCap,
                  endCap: Cap.roundCap,
                  patterns: [PatternItem.dash(14), PatternItem.gap(8)],
                ),
              );
            }
          }

          for (int i = 0; i < result.segments.length; i++) {
            final RouteSegment segment = result.segments[i];

            final Color polyColor = MapsService.parseHexColor(
              segment.routeColor,
              fallback: i == 0 ? Colors.blue : Colors.green,
            );
            polylines.add(
              Polyline(
                polylineId: PolylineId('segment_$i'),
                points: segment.segmentPolyline,
                color: polyColor,
                width: 6,
                jointType: JointType.round,
                startCap: Cap.roundCap,
                endCap: Cap.roundCap,
              ),
            );

            // Boarding marker for the segment
            markers.add(
              Marker(
                markerId: MarkerId('boarding_$i'),
                position: segment.startPoint,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure),
                infoWindow: InfoWindow(
                  title: 'نقطة صعود (${segment.lineCode})',
                  snippet: segment.startLandmarkName,
                ),
              ),
            );

            if (i < result.segments.length - 1) {
              final RouteSegment nextSegment = result.segments[i + 1];
              markers.add(
                Marker(
                  markerId: MarkerId('transfer_$i'),
                  position: segment.endPoint,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueYellow),
                  infoWindow: InfoWindow(
                    title: 'نقطة تحويل (${segment.endLandmarkName})',
                    snippet:
                        'من ${segment.lineCode} إلى ${nextSegment.lineCode}',
                  ),
                ),
              );

              // Walking connector between transfer drop-off and next boarding point
              if (MapsService.calculateDistance(
                    segment.endPoint.latitude,
                    segment.endPoint.longitude,
                    nextSegment.startPoint.latitude,
                    nextSegment.startPoint.longitude,
                  ) >
                  5) {
                final List<LatLng> walkTransferPoints =
                    await MapsService.getDirectionsPolyline(
                  segment.endPoint,
                  nextSegment.startPoint,
                );
                polylines.add(
                  Polyline(
                    polylineId: PolylineId('walk_transfer_$i'),
                    points: walkTransferPoints.isNotEmpty
                        ? walkTransferPoints
                        : <LatLng>[segment.endPoint, nextSegment.startPoint],
                    color: Colors.orange,
                    width: 4,
                    geodesic: true,
                    jointType: JointType.round,
                    startCap: Cap.roundCap,
                    endCap: Cap.roundCap,
                    patterns: [PatternItem.dash(14), PatternItem.gap(8)],
                  ),
                );
              }
            } else {
              // Last segment drop-off marker
              markers.add(
                Marker(
                  markerId: MarkerId('dropoff_$i'),
                  position: segment.endPoint,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueOrange),
                  infoWindow: InfoWindow(
                    title: 'نقطة النزول (${segment.lineCode})',
                    snippet: segment.endLandmarkName,
                  ),
                ),
              );

              // Walking segment from last drop-off to destination
              if (MapsService.calculateDistance(
                    segment.endPoint.latitude,
                    segment.endPoint.longitude,
                    _endLocation!.latitude,
                    _endLocation!.longitude,
                  ) >
                  10) {
                final List<LatLng> walkFromDropoffPoints =
                    await MapsService.getDirectionsPolyline(
                  segment.endPoint,
                  _endLocation!,
                );
                polylines.add(
                  Polyline(
                    polylineId: const PolylineId('walk_from_last_dropoff'),
                    points: walkFromDropoffPoints.isNotEmpty
                        ? walkFromDropoffPoints
                        : <LatLng>[segment.endPoint, _endLocation!],
                    color: Colors.blueAccent,
                    width: 5,
                    geodesic: true,
                    jointType: JointType.round,
                    startCap: Cap.roundCap,
                    endCap: Cap.roundCap,
                    patterns: [PatternItem.dash(14), PatternItem.gap(8)],
                  ),
                );
              }
            }
          }
        }

        if (!mounted) return;
        setState(() {
          _routeResult = result;
          _routePolylines = polylines;
          _routeMarkers = markers;
          _loadingRoute = false;
        });

        if (_mapController != null) {
          final List<LatLng> allPoints = <LatLng>[
            _startLocation!,
            _endLocation!,
            for (final poly in polylines) ...poly.points,
          ];
          try {
            final LatLngBounds bounds =
                MapsService.boundsFromLatLngList(allPoints);
            await _mapController!.animateCamera(
              CameraUpdate.newLatLngBounds(bounds, 60),
            );
          } catch (e) {
            debugPrint('Bounds camera animation error: $e');
          }
        }
      } else {
        if (!mounted) return;
        setState(() {
          _loadingRoute = false;
          _errorMessage = result.message;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRoute = false;
        _errorMessage = 'حدث خطأ أثناء تخطيط المسار';
      });
    }
  }

  /// Build the Landmark Autocomplete & Category Filter section
  Widget _buildLandmarkSearchSuggestions() {
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _activeSearchField == _ActiveSearchField.from
                    ? 'اختر معلم الانطلاق (من):'
                    : 'اختر معلم الوجهة (إلى):',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.blue,
                ),
              ),
              TextButton.icon(
                onPressed: () => openMapOverlay(
                  forFromField: _activeSearchField == _ActiveSearchField.from,
                ),
                icon: const Icon(Icons.map, size: 16, color: Colors.red),
                label: const Text(
                  'تحديد من الخريطة',
                  style: TextStyle(fontSize: 12, color: Colors.red),
                ),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: const Text('الكل', style: TextStyle(fontSize: 12)),
                    selected: _selectedCategoryFilter == null,
                    onSelected: (_) {
                      setState(() {
                        _selectedCategoryFilter = null;
                      });
                      _filterLandmarks(
                        _activeSearchField == _ActiveSearchField.from
                            ? fromController.text
                            : toController.text,
                      );
                    },
                  ),
                ),
                ...LandmarkCategory.values.map((cat) {
                  final bool isSelected = _selectedCategoryFilter == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      avatar: Icon(
                        LandmarkCategoryUiHelper.iconFor(cat),
                        size: 15,
                        color: isSelected ? Colors.white : Colors.blueGrey,
                      ),
                      label: Text(
                        LandmarkCategoryUiHelper.labelAr(cat),
                        style: TextStyle(
                          fontSize: 12,
                          color: isSelected ? Colors.white : Colors.black87,
                        ),
                      ),
                      selectedColor: Colors.blue,
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          _selectedCategoryFilter = selected ? cat : null;
                        });
                        _filterLandmarks(
                          _activeSearchField == _ActiveSearchField.from
                              ? fromController.text
                              : toController.text,
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (_filteredLandmarkResults.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'لا توجد معالم مطابقة للبحث',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 210),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _filteredLandmarkResults.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final LandmarkSearchResult item =
                      _filteredLandmarkResults[index];
                  final LandmarkModel lm = item.landmark;
                  return ListTile(
                    dense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    leading: CircleAvatar(
                      radius: 17,
                      backgroundColor: Colors.blue.withValues(alpha: 0.12),
                      child: Icon(
                        LandmarkCategoryUiHelper.iconFor(lm.category),
                        size: 18,
                        color: Colors.blue[800],
                      ),
                    ),
                    title: Text(
                      lm.nameAr,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '${LandmarkCategoryUiHelper.labelAr(lm.category)} • ${lm.nameEn}',
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      children: item.passingLines.take(3).map((line) {
                        final Color badgeColor =
                            MapsService.parseHexColor(line.routeColor);
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            line.lineCode,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    onTap: () => _selectLandmarkResult(item),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Build a card widget for displaying route segment information
  Widget _buildRouteSegmentCard({
    required RouteSegment segment,
    required bool isFirstSegment,
  }) {
    final Color segmentColor = MapsService.parseHexColor(
      segment.routeColor,
      fallback: isFirstSegment ? Colors.green : Colors.blue,
    );
    final String directionLabel =
        segment.direction == DirectionType.BACK ? 'عودة (BACK)' : 'ذهاب (GO)';
    final String currencyLabel =
        segment.fare.currency == 'YER' ? 'ريال' : segment.fare.currency;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: segmentColor.withValues(alpha: 0.3)),
      ),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: segmentColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    segment.lineCode,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        segment.displayNameAr.isNotEmpty
                            ? segment.displayNameAr
                            : segment.busLineName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: segmentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'اتجاه: $directionLabel',
                          style: TextStyle(
                            color: segmentColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MapsService.formatDistance(segment.distanceMeters),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: segmentColor,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      '${segment.estimatedMinutes} دقيقة',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[700],
                      ),
                    ),
                    Text(
                      '${segment.fare.amount} $currencyLabel',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              children: [
                const Icon(Icons.login, color: Colors.green, size: 18),
                const SizedBox(width: 6),
                const Text(
                  'نقطة الصعود: ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Expanded(
                  child: Text(
                    segment.startLandmarkName,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.logout, color: Colors.red, size: 18),
                const SizedBox(width: 6),
                const Text(
                  'نقطة النزول: ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Expanded(
                  child: Text(
                    segment.endLandmarkName,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripSummaryMetric({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[700],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: _startLocation != null
                  ? CameraPosition(target: _startLocation!, zoom: 15)
                  : MapsService.getInitialCameraPosition(),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              compassEnabled: true,
              markers: _routeMarkers,
              polylines: _routePolylines,
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
              },
              onTap: _onMapTap,
            ),
            if (_isSelectingLocation)
              Positioned(
                top: 50,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.white),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectingForFromField
                              ? 'انقر على الخريطة لاختيار نقطة الانطلاق'
                              : 'انقر على الخريطة لاختيار الوجهة',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _cancelLocationSelection,
                        child: const Text(
                          'إلغاء',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              bottom: 120,
              right: 16,
              child: FloatingActionButton(
                heroTag: 'plan_my_location_fab',
                mini: true,
                onPressed: () {
                  if (_currentPosition != null && _mapController != null) {
                    _mapController!.animateCamera(
                      CameraUpdate.newCameraPosition(
                        CameraPosition(
                          target: LatLng(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                          ),
                          zoom: 15,
                        ),
                      ),
                    );
                  } else {
                    _detectCurrentLocation();
                  }
                },
                child: const Icon(Icons.my_location),
              ),
            ),
            if (_errorMessage.isNotEmpty)
              Positioned(
                top: 50,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _errorMessage,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            NotificationListener<DraggableScrollableNotification>(
              onNotification: (notification) {
                setState(() {
                  _sheetExtent = notification.extent;
                });
                return true;
              },
              child: DraggableScrollableSheet(
                initialChildSize: _sheetExtent,
                minChildSize: 0.12,
                maxChildSize: 0.85,
                builder: (context, scrollController) {
                  final bool showHowItWorks = _sheetExtent > 0.45 &&
                      _activeSearchField == _ActiveSearchField.none;
                  return Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: ListView(
                      controller: scrollController,
                      padding: EdgeInsets.zero,
                      children: [
                        Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 8),
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        if (!_isSelectingLocation)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 0,
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: TextField(
                                        controller: fromController,
                                        focusNode: _fromFocusNode,
                                        readOnly: false,
                                        onTap: () {
                                          setState(() {
                                            _activeSearchField =
                                                _ActiveSearchField.from;
                                          });
                                          _filterLandmarks(fromController.text);
                                        },
                                        onChanged: (val) {
                                          setState(() {
                                            _activeSearchField =
                                                _ActiveSearchField.from;
                                          });
                                          _filterLandmarks(val);
                                        },
                                        decoration: InputDecoration(
                                          filled: true,
                                          fillColor: Colors.grey[100],
                                          prefixIcon: const Icon(
                                            Icons.trip_origin,
                                            color: Colors.green,
                                            size: 20,
                                          ),
                                          suffixIcon:
                                              fromController.text.isNotEmpty
                                                  ? IconButton(
                                                      icon: const Icon(
                                                        Icons.clear,
                                                        size: 18,
                                                      ),
                                                      onPressed: () {
                                                        setState(() {
                                                          fromController.clear();
                                                          _startLocation = null;
                                                          _activeSearchField =
                                                              _ActiveSearchField
                                                                  .from;
                                                        });
                                                        _filterLandmarks('');
                                                      },
                                                    )
                                                  : null,
                                          hintText: _loadingLocation
                                              ? 'جاري تحديد الموقع...'
                                              : 'من: (ابحث عن معلم أو محطة)',
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            vertical: 14,
                                            horizontal: 16,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.swap_vert,
                                        color: Colors.blue,
                                      ),
                                      onPressed: swapFields,
                                      tooltip: 'تبديل',
                                    ),
                                  ],
                                ),
                                if (!fromController.text
                                    .startsWith('موقعي الحالي'))
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: useMyLocation,
                                      icon: const Icon(
                                        Icons.my_location,
                                        color: Colors.blue,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'استخدم موقعي الحالي',
                                        style: TextStyle(color: Colors.blue),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: TextField(
                                        controller: toController,
                                        focusNode: _toFocusNode,
                                        readOnly: false,
                                        onTap: () {
                                          setState(() {
                                            _activeSearchField =
                                                _ActiveSearchField.to;
                                          });
                                          _filterLandmarks(toController.text);
                                        },
                                        onChanged: (val) {
                                          setState(() {
                                            _activeSearchField =
                                                _ActiveSearchField.to;
                                          });
                                          _filterLandmarks(val);
                                        },
                                        decoration: InputDecoration(
                                          filled: true,
                                          fillColor: Colors.grey[100],
                                          prefixIcon: const Icon(
                                            Icons.flag,
                                            color: Colors.red,
                                            size: 20,
                                          ),
                                          hintText:
                                              'إلى: (ابحث عن معلم، جامعة، سوق...)',
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            vertical: 14,
                                            horizontal: 16,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                          suffixIcon: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (toController.text.isNotEmpty)
                                                IconButton(
                                                  icon: const Icon(
                                                    Icons.clear,
                                                    size: 18,
                                                  ),
                                                  onPressed: () {
                                                    setState(() {
                                                      toController.clear();
                                                      _endLocation = null;
                                                      _activeSearchField =
                                                          _ActiveSearchField.to;
                                                    });
                                                    _filterLandmarks('');
                                                  },
                                                ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.location_on,
                                                  color: Colors.red,
                                                ),
                                                onPressed: () => openMapOverlay(
                                                    forFromField: false),
                                                tooltip: 'اختيار من الخريطة',
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 16,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                      onPressed: _loadingRoute
                                          ? null
                                          : () => _planRoute(),
                                      child: _loadingRoute
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.search,
                                              color: Colors.white,
                                            ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () =>
                                          openMapOverlay(forFromField: false),
                                      icon: const Icon(
                                        Icons.location_on,
                                        color: Colors.red,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'اختيار من الخريطة',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _activeSearchField =
                                              _activeSearchField ==
                                                      _ActiveSearchField.none
                                                  ? _ActiveSearchField.to
                                                  : _ActiveSearchField.none;
                                        });
                                        if (_activeSearchField !=
                                            _ActiveSearchField.none) {
                                          _filterLandmarks(toController.text);
                                        }
                                      },
                                      icon: Icon(
                                        _activeSearchField ==
                                                _ActiveSearchField.none
                                            ? Icons.place_outlined
                                            : Icons.expand_less,
                                        color: Colors.blue,
                                        size: 18,
                                      ),
                                      label: Text(
                                        _activeSearchField ==
                                                _ActiveSearchField.none
                                            ? 'تصفح المعالم (${_allLandmarkResults.length})'
                                            : 'إخفاء المعالم',
                                        style:
                                            const TextStyle(color: Colors.blue),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_activeSearchField !=
                                    _ActiveSearchField.none)
                                  _buildLandmarkSearchSuggestions(),
                              ],
                            ),
                          ),
                        if (_routeResult != null &&
                            (_routeResult!.status == 'success' ||
                                _routeResult!.status == 'walking') &&
                            !_isSelectingLocation)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'تفاصيل الرحلة',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _buildTripSummaryMetric(
                                      icon: Icons.straighten,
                                      label: 'إجمالي المسافة',
                                      value: MapsService.formatDistance(
                                        _routeResult!.totalDistanceMeters,
                                      ),
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 8),
                                    _buildTripSummaryMetric(
                                      icon: Icons.access_time,
                                      label: 'الوقت المقدر',
                                      value:
                                          '${_routeResult!.totalEstimatedMinutes} دقيقة',
                                      color: Colors.teal,
                                    ),
                                    const SizedBox(width: 8),
                                    _buildTripSummaryMetric(
                                      icon: Icons.payments_outlined,
                                      label: 'إجمالي التكلفة',
                                      value:
                                          '${_routeResult!.totalFare.amount} ${_routeResult!.totalFare.currency == 'YER' ? 'ريال' : _routeResult!.totalFare.currency}',
                                      color: Colors.green,
                                    ),
                                    const SizedBox(width: 8),
                                    _buildTripSummaryMetric(
                                      icon: Icons.transfer_within_a_station,
                                      label: 'عدد التحويلات',
                                      value: '${_routeResult!.transferCount}',
                                      color: _routeResult!.transferCount == 0
                                          ? Colors.indigo
                                          : Colors.orange,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (_routeResult!.status == 'walking')
                                  Card(
                                    margin:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 40,
                                                height: 40,
                                                decoration: BoxDecoration(
                                                  color: Colors.orange,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: const Icon(
                                                  Icons.directions_walk,
                                                  color: Colors.white,
                                                  size: 20,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Text(
                                                      'مشي مباشر',
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 16,
                                                      ),
                                                    ),
                                                    Text(
                                                      '${fromController.text} ← ${toController.text}',
                                                      style: TextStyle(
                                                        color: Colors.grey[600],
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                MapsService.formatDistance(
                                                  _routeResult!
                                                      .totalDistanceMeters,
                                                ),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.orange,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          const Text(
                                            'المسافة قصيرة ضمن نطاق المشي، يمكنك المشي مباشرة إلى وجهتك.',
                                            style:
                                                TextStyle(color: Colors.grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else ...[
                                  for (int i = 0;
                                      i < _routeResult!.segments.length;
                                      i++) ...[
                                    _buildRouteSegmentCard(
                                      segment: _routeResult!.segments[i],
                                      isFirstSegment: i == 0,
                                    ),
                                    if (i < _routeResult!.segments.length - 1)
                                      Container(
                                        margin: const EdgeInsets.symmetric(
                                          vertical: 4,
                                          horizontal: 8,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.orange
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: Colors.orange
                                                .withValues(alpha: 0.4),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.sync_alt,
                                              color: Colors.orange,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'نقطة تحويل: انزل عند (${_routeResult!.segments[i].endLandmarkName}) وانتقل إلى باص (${_routeResult!.segments[i + 1].lineCode})',
                                                style: const TextStyle(
                                                  color: Colors.black87,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ],
                              ],
                            ),
                          )
                        else if (showHowItWorks && !_isSelectingLocation)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'كيف تعمل',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.search, color: Colors.blue),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'ابحث من أين تريد أن تبدأ ومن أين تنتهي رحلتك عبر معالم وشوارع العاصمة صنعاء.',
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.alt_route, color: Colors.green),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'اعثر على أفضل مسار مباشر أو بالتحويل مع حساب المسافة والوقت والتكلفة.',
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.emoji_emotions,
                                      color: Colors.orange,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'استمتع بوجهتك: استرخ وتنقل براحة!',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
