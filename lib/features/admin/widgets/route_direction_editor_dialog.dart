import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants.dart';
import '../../../core/models/models.dart';
import '../../../core/services/maps_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/transit_colors.dart';
import '../../../core/utils/polyline_codec.dart';

/// Interactive Dialog for creating or editing a [RouteDirectionModel]
/// (Section 10.6 & FR-12 of Mwasalati Firestore Architecture v1.1).
///
/// Includes an **Interactive Polyline Map Editor** where the Super Admin can:
/// - Tap on the map to add polyline vertices visually.
/// - Reverse an existing `GO` polyline & landmark order in one click to create `BACK`.
/// - Connect selected `landmarkIds[]` automatically.
/// - Automatically compute `encodedPolyline`, `distanceKm`, and `estimatedMinutes`.
class RouteDirectionEditorDialog extends StatefulWidget {
  final RouteDirectionModel? existing;
  final List<BusLineModel> busLines;
  final List<CityModel> cities;
  final List<LandmarkModel> landmarks;
  final List<RouteDirectionModel> allDirections;
  final String currentVersionId;
  final String adminUid;

  const RouteDirectionEditorDialog({
    super.key,
    this.existing,
    required this.busLines,
    required this.cities,
    required this.landmarks,
    required this.allDirections,
    required this.currentVersionId,
    required this.adminUid,
  });

  @override
  State<RouteDirectionEditorDialog> createState() =>
      _RouteDirectionEditorDialogState();
}

class _RouteDirectionEditorDialogState
    extends State<RouteDirectionEditorDialog> {
  late TextEditingController _directionIdCtrl;
  late TextEditingController _displayNameArCtrl;
  late TextEditingController _displayNameEnCtrl;
  late TextEditingController _fareAmountCtrl;
  late TextEditingController _fareCurrencyCtrl;
  late TextEditingController _distanceKmCtrl;
  late TextEditingController _encodedPolylineCtrl;

  late String _selectedCityId;
  late String _selectedLineId;
  late String _selectedPassengerCapacity;
  late DirectionType _selectedDirection;
  late RecordStatus _selectedStatus;
  String? _startLandmarkId;
  String? _endLandmarkId;
  late List<String> _selectedLandmarkIds;
  late List<LatLng> _polylinePoints;

  GoogleMapController? _mapController;

  @override
  void initState() {
    super.initState();
    final RouteDirectionModel? ex = widget.existing;

    _selectedCityId = ex?.cityId ??
        (widget.cities.isNotEmpty ? widget.cities.first.cityId : 'sanaa');
    _selectedLineId = ex?.lineId ??
        (widget.busLines.isNotEmpty ? widget.busLines.first.lineId : 'line_sna1');
    _selectedPassengerCapacity = ex?.passengerCapacity ??
        _selectedBusLine?.passengerCapacity ??
        '14';
    _selectedDirection = ex?.direction ?? DirectionType.GO;
    _selectedStatus = ex?.status ?? RecordStatus.ACTIVE;

    _selectedLandmarkIds = ex != null
        ? List<String>.from(ex.landmarkIds)
        : <String>[];
    _startLandmarkId = ex?.startLandmarkId ??
        (_selectedLandmarkIds.isNotEmpty ? _selectedLandmarkIds.first : null);
    _endLandmarkId = ex?.endLandmarkId ??
        (_selectedLandmarkIds.isNotEmpty ? _selectedLandmarkIds.last : null);

    _polylinePoints = ex != null
        ? List<LatLng>.from(ex.decodedPolyline)
        : <LatLng>[];

    final String defaultId = ex?.directionId ??
        'dir_${_selectedLineId.replaceFirst('line_', '')}_${_selectedDirection == DirectionType.GO ? 'go' : 'back'}';

    _directionIdCtrl = TextEditingController(text: defaultId);
    _displayNameArCtrl = TextEditingController(text: ex?.displayNameAr ?? '');
    _displayNameEnCtrl = TextEditingController(text: ex?.displayNameEn ?? '');
    _fareAmountCtrl =
        TextEditingController(text: '${ex?.fare.amount ?? 100}');
    _fareCurrencyCtrl =
        TextEditingController(text: ex?.fare.currency ?? 'YER');
    _distanceKmCtrl = TextEditingController(
      text: (ex?.distanceKm ?? 0.0).toStringAsFixed(2),
    );
    _encodedPolylineCtrl = TextEditingController(
      text: ex?.encodedPolyline ??
          PolylineCodec.encodePolyline(_polylinePoints),
    );

    if (ex == null) {
      _autoFillDisplayNames();
    }
  }

  @override
  void dispose() {
    _directionIdCtrl.dispose();
    _displayNameArCtrl.dispose();
    _displayNameEnCtrl.dispose();
    _fareAmountCtrl.dispose();
    _fareCurrencyCtrl.dispose();
    _distanceKmCtrl.dispose();
    _encodedPolylineCtrl.dispose();
    super.dispose();
  }

  BusLineModel? get _selectedBusLine {
    for (final line in widget.busLines) {
      if (line.lineId == _selectedLineId) return line;
    }
    return widget.busLines.isNotEmpty ? widget.busLines.first : null;
  }

  LandmarkModel? _findLandmark(String? id) {
    if (id == null) return null;
    for (final lm in widget.landmarks) {
      if (lm.landmarkId == id) return lm;
    }
    return null;
  }

  void _autoFillDisplayNames() {
    final BusLineModel? line = _selectedBusLine;
    final LandmarkModel? startLm = _findLandmark(_startLandmarkId);
    final LandmarkModel? endLm = _findLandmark(_endLandmarkId);
    final String code = line?.lineCode ?? '';

    if (startLm != null && endLm != null) {
      _displayNameArCtrl.text =
          '$code: ${startLm.nameAr} ← ${endLm.nameAr}';
      _displayNameEnCtrl.text =
          '$code: ${startLm.nameEn} -> ${endLm.nameEn}';
    } else if (line != null) {
      final String dirAr =
          _selectedDirection == DirectionType.GO ? 'ذهاب' : 'عودة';
      final String dirEn =
          _selectedDirection == DirectionType.GO ? 'GO' : 'BACK';
      _displayNameArCtrl.text = '$code: ${line.nameAr} ($dirAr)';
      _displayNameEnCtrl.text = '$code: ${line.nameEn} ($dirEn)';
    }

    if (widget.existing == null) {
      final String shortLine = _selectedLineId.replaceFirst('line_', '');
      final String dirSuffix =
          _selectedDirection == DirectionType.GO ? 'go' : 'back';
      _directionIdCtrl.text = 'dir_${shortLine}_$dirSuffix';
    }
  }

  void _recalculatePolylineMetrics() {
    final String encoded = PolylineCodec.encodePolyline(_polylinePoints);
    _encodedPolylineCtrl.text = encoded;

    double meters = 0.0;
    for (int i = 0; i < _polylinePoints.length - 1; i++) {
      meters += Geolocator.distanceBetween(
        _polylinePoints[i].latitude,
        _polylinePoints[i].longitude,
        _polylinePoints[i + 1].latitude,
        _polylinePoints[i + 1].longitude,
      );
    }
    final double km = double.parse((meters / 1000.0).toStringAsFixed(2));
    _distanceKmCtrl.text = km.toStringAsFixed(2);
  }

  void _onMapTapAddPoint(LatLng point) {
    setState(() {
      _polylinePoints.add(point);
      _recalculatePolylineMetrics();
    });
  }

  void _undoLastPoint() {
    if (_polylinePoints.isEmpty) return;
    setState(() {
      _polylinePoints.removeLast();
      _recalculatePolylineMetrics();
    });
  }

  void _clearPoints() {
    setState(() {
      _polylinePoints.clear();
      _recalculatePolylineMetrics();
    });
  }

  /// Reverses current polyline points and landmark order (or copies from the sibling GO direction
  /// if current polyline is empty) to build a BACK direction effortlessly.
  void _reverseOrCopyFromSiblingDirection() {
    setState(() {
      if (_polylinePoints.isEmpty) {
        // Find sibling direction for the same bus line
        for (final dir in widget.allDirections) {
          if (dir.lineId == _selectedLineId &&
              dir.decodedPolyline.isNotEmpty) {
            _polylinePoints = dir.decodedPolyline.reversed.toList();
            if (dir.landmarkIds.isNotEmpty) {
              _selectedLandmarkIds = dir.landmarkIds.reversed.toList();
            }
            break;
          }
        }
      } else {
        _polylinePoints = _polylinePoints.reversed.toList();
        if (_selectedLandmarkIds.length > 1) {
          _selectedLandmarkIds = _selectedLandmarkIds.reversed.toList();
        }
      }

      if (_selectedLandmarkIds.isNotEmpty) {
        _startLandmarkId = _selectedLandmarkIds.first;
        _endLandmarkId = _selectedLandmarkIds.last;
      }
      _autoFillDisplayNames();
      _recalculatePolylineMetrics();
    });
  }

  void _generatePolylineFromSelectedLandmarks() {
    final List<LatLng> pts = [];
    for (final String id in _selectedLandmarkIds) {
      final LandmarkModel? lm = _findLandmark(id);
      if (lm != null) {
        pts.add(lm.latLng);
      }
    }
    if (pts.isEmpty) return;
    setState(() {
      _polylinePoints = pts;
      _recalculatePolylineMetrics();
    });
    if (_mapController != null && pts.isNotEmpty) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(pts.first, 14),
      );
    }
  }

  void _toggleLandmarkInRoute(String landmarkId) {
    setState(() {
      if (_selectedLandmarkIds.contains(landmarkId)) {
        _selectedLandmarkIds.remove(landmarkId);
      } else {
        _selectedLandmarkIds.add(landmarkId);
      }
      if (_selectedLandmarkIds.isNotEmpty) {
        _startLandmarkId = _selectedLandmarkIds.first;
        _endLandmarkId = _selectedLandmarkIds.last;
      }
      _autoFillDisplayNames();
    });
  }

  void _moveLandmarkOrder(int index, int delta) {
    final int newIndex = index + delta;
    if (newIndex < 0 || newIndex >= _selectedLandmarkIds.length) return;
    setState(() {
      final String item = _selectedLandmarkIds.removeAt(index);
      _selectedLandmarkIds.insert(newIndex, item);
      _startLandmarkId = _selectedLandmarkIds.first;
      _endLandmarkId = _selectedLandmarkIds.last;
      _autoFillDisplayNames();
    });
  }

  void _submit() {
    final String dirId = _directionIdCtrl.text.trim();
    if (dirId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال معرف الاتجاه directionId')),
      );
      return;
    }

    final String encoded = _encodedPolylineCtrl.text.trim().isNotEmpty
        ? _encodedPolylineCtrl.text.trim()
        : PolylineCodec.encodePolyline(_polylinePoints);

    if (encoded.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'يرجى رسم مسار الخط على الخريطة التفاعلية (نقطتين على الأقل)',
          ),
        ),
      );
      return;
    }

    final String startId = _startLandmarkId ??
        (_selectedLandmarkIds.isNotEmpty
            ? _selectedLandmarkIds.first
            : (widget.landmarks.isNotEmpty
                ? widget.landmarks.first.landmarkId
                : 'land_001'));
    final String endId = _endLandmarkId ??
        (_selectedLandmarkIds.isNotEmpty
            ? _selectedLandmarkIds.last
            : (widget.landmarks.isNotEmpty
                ? widget.landmarks.last.landmarkId
                : 'land_002'));

    final List<String> finalLandmarkIds = _selectedLandmarkIds.isNotEmpty
        ? _selectedLandmarkIds
        : <String>[startId, if (endId != startId) endId];

    final num fareAmount = num.tryParse(_fareAmountCtrl.text.trim()) ?? 100;
    final String fareCurrency = _fareCurrencyCtrl.text.trim().isEmpty
        ? 'YER'
        : _fareCurrencyCtrl.text.trim();
    final double distKm =
        double.tryParse(_distanceKmCtrl.text.trim()) ?? 1.0;
    final DateTime now = DateTime.now();

    final RouteDirectionModel model = RouteDirectionModel(
      directionId: dirId,
      lineId: _selectedLineId,
      cityId: _selectedCityId,
      direction: _selectedDirection,
      displayNameAr: _displayNameArCtrl.text.trim().isEmpty
          ? dirId
          : _displayNameArCtrl.text.trim(),
      displayNameEn: _displayNameEnCtrl.text.trim().isEmpty
          ? dirId
          : _displayNameEnCtrl.text.trim(),
      startLandmarkId: startId,
      endLandmarkId: endId,
      encodedPolyline: encoded,
      landmarkIds: finalLandmarkIds,
      fare: FareModel(amount: fareAmount, currency: fareCurrency),
      distanceKm: distKm,
      passengerCapacity: _selectedPassengerCapacity,
      status: _selectedStatus,
      versionId: widget.existing?.versionId ?? widget.currentVersionId,
      createdAt: widget.existing?.createdAt ?? now,
      updatedAt: now,
      createdBy: widget.existing?.createdBy ?? widget.adminUid,
      updatedBy: widget.adminUid,
    );

    Navigator.of(context).pop(model);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TransitColors transit = TransitColors.of(context);
    final BusLineModel? line = _selectedBusLine;
    final Color lineColor =
        MapsService.parseHexColor(line?.routeColor ?? '#1976D2');
    final Color onLineColor = transit.onLineColor(lineColor);

    final Set<Marker> mapMarkers = {};
    for (int i = 0; i < _polylinePoints.length; i++) {
      final bool isFirst = i == 0;
      final bool isLast =
          i == _polylinePoints.length - 1 && _polylinePoints.length > 1;
      mapMarkers.add(
        Marker(
          markerId: MarkerId('pt_$i'),
          position: _polylinePoints[i],
          icon: BitmapDescriptor.defaultMarkerWithHue(
            isFirst
                ? BitmapDescriptor.hueGreen
                : isLast
                    ? BitmapDescriptor.hueRed
                    : BitmapDescriptor.hueAzure,
          ),
          infoWindow: InfoWindow(
            title: isFirst
                ? 'نقطة البداية (1)'
                : isLast
                    ? 'نقطة النهاية (${i + 1})'
                    : 'نقطة مسار (${i + 1})',
          ),
        ),
      );
    }

    final Set<Polyline> mapPolylines = {
      if (_polylinePoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('editor_polyline'),
          points: _polylinePoints,
          color: lineColor,
          width: 5,
        ),
    };

    final LatLng initialTarget = _polylinePoints.isNotEmpty
        ? _polylinePoints.first
        : const LatLng(
            AppConstants.defaultLatitude,
            AppConstants.defaultLongitude,
          );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        insetPadding: const EdgeInsets.all(AppSpace.lg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 780),
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.lg,
                  vertical: AppSpace.md,
                ),
                decoration: BoxDecoration(
                  color: lineColor.withValues(alpha: 0.14),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.card),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.alt_route, color: lineColor),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? 'إضافة مسار اتجاه جديد (RouteDirection + Map Editor)'
                            : 'تعديل مسار الاتجاه (${widget.existing!.directionId})',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.all(AppSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Row 1: Line, Direction, City, Status
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 240,
                            child: DropdownButtonFormField<String>(
                              value: _selectedLineId,
                              decoration: const InputDecoration(
                                labelText: 'خط الباص (lineId)',
                                isDense: true,
                              ),
                              items: widget.busLines.map((b) {
                                return DropdownMenuItem<String>(
                                  value: b.lineId,
                                  child: Text('${b.lineCode} - ${b.nameAr}'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val == null) return;
                                setState(() {
                                  _selectedLineId = val;
                                  _autoFillDisplayNames();
                                });
                              },
                            ),
                          ),
                          SizedBox(
                            width: 180,
                            child: DropdownButtonFormField<DirectionType>(
                              value: _selectedDirection,
                              decoration: const InputDecoration(
                                labelText: 'الاتجاه (direction)',
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: DirectionType.GO,
                                  child: Text('ذهاب (GO)'),
                                ),
                                DropdownMenuItem(
                                  value: DirectionType.BACK,
                                  child: Text('عودة (BACK)'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val == null) return;
                                setState(() {
                                  _selectedDirection = val;
                                  _autoFillDisplayNames();
                                });
                              },
                            ),
                          ),
                          SizedBox(
                            width: 160,
                            child: DropdownButtonFormField<String>(
                              value: _selectedCityId,
                              decoration: const InputDecoration(
                                labelText: 'المدينة (cityId)',
                                isDense: true,
                              ),
                              items: widget.cities.map((c) {
                                return DropdownMenuItem<String>(
                                  value: c.cityId,
                                  child: Text('${c.nameAr} (${c.cityId})'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedCityId = val);
                                }
                              },
                            ),
                          ),
                          SizedBox(
                            width: 160,
                            child: DropdownButtonFormField<RecordStatus>(
                              value: _selectedStatus,
                              decoration: const InputDecoration(
                                labelText: 'الحالة (status)',
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: RecordStatus.ACTIVE,
                                  child: Text('نشط (ACTIVE)'),
                                ),
                                DropdownMenuItem(
                                  value: RecordStatus.ARCHIVED,
                                  child: Text('مؤرشف (ARCHIVED)'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedStatus = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Row 2: IDs & Display Names
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _directionIdCtrl,
                              readOnly: widget.existing != null,
                              decoration: const InputDecoration(
                                labelText: 'معرف الاتجاه (directionId)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _displayNameArCtrl,
                              decoration: const InputDecoration(
                                labelText: 'اسم العرض بالعربية (displayNameAr)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _displayNameEnCtrl,
                              decoration: const InputDecoration(
                                labelText:
                                    'اسم العرض بالإنجليزية (displayNameEn)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Row 3: Fare, Distance, Passenger Capacity
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _fareAmountCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'التسعيرة (fare.amount)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _fareCurrencyCtrl,
                              decoration: const InputDecoration(
                                labelText: 'العملة (fare.currency)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _distanceKmCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'المسافة كم (distanceKm)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedPassengerCapacity,
                              decoration: const InputDecoration(
                                labelText: 'سعة الباص (passengerCapacity)',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: <String>{
                                '7',
                                '14',
                                '24',
                                '7/14',
                                _selectedPassengerCapacity,
                              }.map((String cap) {
                                return DropdownMenuItem<String>(
                                  value: cap,
                                  child: Text(
                                    PassengerCapacityFormatter.format(cap),
                                  ),
                                );
                              }).toList(),
                              onChanged: (String? val) {
                                if (val != null) {
                                  setState(
                                    () => _selectedPassengerCapacity = val,
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Landmarks Selection & Ordering
                      Container(
                        padding: const EdgeInsetsDirectional.all(AppSpace.md),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius:
                              BorderRadius.circular(AppRadius.input),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'المعالم والمحطات المرتبطة بالاتجاه (landmarkIds[]، البداية والنهاية):',
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpace.sm),
                                Text(
                                  'تم اختيار ${_selectedLandmarkIds.length} محطة',
                                  style: TextStyle(
                                    color: lineColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: widget.landmarks.map((lm) {
                                final bool isSelected = _selectedLandmarkIds
                                    .contains(lm.landmarkId);
                                return FilterChip(
                                  label: Text(
                                    lm.nameAr,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isSelected
                                          ? onLineColor
                                          : scheme.onSurface,
                                    ),
                                  ),
                                  selectedColor: lineColor,
                                  checkmarkColor: onLineColor,
                                  selected: isSelected,
                                  onSelected: (_) =>
                                      _toggleLandmarkInRoute(lm.landmarkId),
                                );
                              }).toList(),
                            ),
                            if (_selectedLandmarkIds.isNotEmpty) ...[
                              const Divider(height: 16),
                              Text(
                                'ترتيب المحطات من البداية (startLandmarkId) إلى النهاية (endLandmarkId):',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: List.generate(
                                  _selectedLandmarkIds.length,
                                  (idx) {
                                    final String id =
                                        _selectedLandmarkIds[idx];
                                    final LandmarkModel? lm = _findLandmark(id);
                                    final bool isStart = idx == 0;
                                    final bool isEnd = idx ==
                                            _selectedLandmarkIds.length - 1 &&
                                        _selectedLandmarkIds.length > 1;
                                    return Container(
                                      padding:
                                          const EdgeInsetsDirectional.symmetric(
                                        horizontal: AppSpace.sm,
                                        vertical: AppSpace.xs,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isStart
                                            ? Colors.green
                                                .withValues(alpha: 0.14)
                                            : isEnd
                                                ? Colors.red
                                                    .withValues(alpha: 0.14)
                                                : scheme.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.chip,
                                        ),
                                        border: Border.all(
                                          color: isStart
                                              ? Colors.green
                                              : isEnd
                                                  ? Colors.red
                                                  : scheme.outlineVariant,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${idx + 1}. ${lm?.nameAr ?? id}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (idx > 0)
                                            InkWell(
                                              onTap: () =>
                                                  _moveLandmarkOrder(idx, -1),
                                              child: const Padding(
                                                padding: EdgeInsets.symmetric(
                                                    horizontal: 2),
                                                child: Icon(
                                                  Icons.arrow_forward,
                                                  size: 14,
                                                ),
                                              ),
                                            ),
                                          if (idx <
                                              _selectedLandmarkIds.length - 1)
                                            InkWell(
                                              onTap: () =>
                                                  _moveLandmarkOrder(idx, 1),
                                              child: const Padding(
                                                padding: EdgeInsets.symmetric(
                                                    horizontal: 2),
                                                child: Icon(
                                                  Icons.arrow_back,
                                                  size: 14,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Interactive Polyline Map Editor
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'محرر المسار التفاعلي (Interactive Polyline Map Editor) — انقر على الخريطة لإضافة نقاط المسار:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'عدد النقاط: ${_polylinePoints.length}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: lineColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _reverseOrCopyFromSiblingDirection,
                            icon: const Icon(Icons.swap_horiz, size: 18),
                            label: const Text(
                              'نسخ / عكس نقاط المسار (إنشاء العودة BACK من الذهاب GO)',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _selectedLandmarkIds.length >= 2
                                ? _generatePolylineFromSelectedLandmarks
                                : null,
                            icon: const Icon(Icons.timeline, size: 18),
                            label: const Text(
                              'ربط المعالم المختارة تلقائياً',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _polylinePoints.isNotEmpty
                                ? _undoLastPoint
                                : null,
                            icon: const Icon(Icons.undo, size: 18),
                            label: const Text(
                              'تراجع عن آخر نقطة',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _polylinePoints.isNotEmpty
                                ? _clearPoints
                                : null,
                            icon: const Icon(
                              Icons.delete_sweep,
                              size: 18,
                              color: Colors.red,
                            ),
                            label: const Text(
                              'مسح النقاط',
                              style: TextStyle(fontSize: 12, color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 260,
                          width: double.infinity,
                          child: GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: initialTarget,
                              zoom: 13.5,
                            ),
                            markers: mapMarkers,
                            polylines: mapPolylines,
                            onMapCreated: (c) => _mapController = c,
                            onTap: _onMapTapAddPoint,
                            myLocationButtonEnabled: false,
                            zoomControlsEnabled: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _encodedPolylineCtrl,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText:
                              'المسار المشفر تلقائياً (encodedPolyline - Google Polyline Algorithm)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Footer Actions
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.lg,
                  vertical: AppSpace.md,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: lineColor,
                        foregroundColor: onLineColor,
                      ),
                      onPressed: _submit,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text(
                        'حفظ مسار الاتجاه وتحديث encodedPolyline',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
