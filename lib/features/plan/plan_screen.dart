import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/google_places_service.dart';
import '../../core/services/route_service.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ui/app_sheet.dart';
import '../../core/widgets/ui/skeleton.dart';
import 'state/landmark_search_controller.dart';
import 'state/plan_controller.dart';
import 'widgets/how_it_works.dart';
import 'widgets/landmark_suggestions.dart';
import 'widgets/map_pick_banner.dart';
import 'widgets/plan_error_banner.dart';
import 'widgets/plan_map_layer.dart';
import 'widgets/quick_actions_row.dart';
import 'widgets/route_alternatives_bar.dart';
import 'widgets/route_search_card.dart';
import 'widgets/transit_timeline.dart';

class PlanScreen extends StatefulWidget {
  final PlanController? controller;

  const PlanScreen({super.key, this.controller});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late final PlanController _controller;
  late final bool _ownsController;
  final FocusNode _fromFocusNode = FocusNode();
  final FocusNode _toFocusNode = FocusNode();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  GoogleMapController? _mapController;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? PlanController();
    _fromFocusNode.addListener(_handleFocusChange);
    _toFocusNode.addListener(_handleFocusChange);
    if (_ownsController) {
      _bootstrap();
    }
  }

  Future<void> _bootstrap() async {
    final LatLng? initial = await _controller.initialize();
    if (!mounted || _isDisposed || initial == null) return;
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: initial, zoom: 15),
      ),
    );
  }

  void _handleFocusChange() {
    if (!mounted || _isDisposed) return;
    if (_fromFocusNode.hasFocus) {
      _controller.searchController.activateField(
        ActiveSearchField.from,
        currentText: _controller.fromController.text,
      );
    } else if (_toFocusNode.hasFocus) {
      _controller.searchController.activateField(
        ActiveSearchField.to,
        currentText: _controller.toController.text,
      );
    }
  }

  Future<void> _animateSheetTo(double target) async {
    if (!_sheetController.isAttached || !mounted || _isDisposed) return;
    final Duration duration = AppMotion.sheet(context);
    if (duration == Duration.zero) {
      _sheetController.jumpTo(target);
    } else {
      await _sheetController.animateTo(
        target,
        duration: duration,
        curve: AppCurves.enter,
      );
    }
  }

  void _handleStartMapPick({required bool forFromField}) {
    FocusScope.of(context).unfocus();
    _controller.startMapPick(forFromField: forFromField);
    _animateSheetTo(0.15);
    _showStatusSnackBar(
      forFromField
          ? 'انقر على الخريطة لاختيار نقطة الانطلاق'
          : 'انقر على الخريطة لاختيار الوجهة',
    );
  }

  void _handleSelectMapCoordinate(LatLng location) {
    final String feedback = _controller.selectLocationFromMap(location);
    _animateSheetTo(0.52);
    _showStatusSnackBar(feedback);
  }

  void _handleConfirmCameraCenterPick() {
    final String feedback = _controller.confirmCameraCenterPick();
    _animateSheetTo(0.52);
    _showStatusSnackBar(feedback);
  }

  void _handleCancelMapPick() {
    _controller.cancelMapPick();
    _animateSheetTo(0.52);
  }

  Future<void> _handleSelectPrediction(GooglePlacePrediction prediction) async {
    FocusScope.of(context).unfocus();
    final LatLng? target = await _controller.selectPlacePrediction(prediction);
    if (!mounted || _isDisposed || target == null) return;
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(target, 16),
    );
  }

  Future<void> _handlePlanRoute() async {
    FocusScope.of(context).unfocus();
    final LatLngBounds? bounds = await _controller.planRoute();
    if (!mounted || _isDisposed || bounds == null) return;
    await _animateSheetTo(0.52);
    if (!mounted || _isDisposed || _mapController == null) return;
    try {
      await _mapController!.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 60),
      );
    } catch (e) {
      debugPrint('Bounds camera animation error: $e');
    }
  }

  void _showStatusSnackBar(String message) {
    if (!mounted || _isDisposed) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _fromFocusNode.removeListener(_handleFocusChange);
    _toFocusNode.removeListener(_handleFocusChange);
    _fromFocusNode.dispose();
    _toFocusNode.dispose();
    _sheetController.dispose();
    _mapController?.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    final double screenHeight = MediaQuery.sizeOf(context).height;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<PlanController>.value(value: _controller),
        ChangeNotifierProvider<LandmarkSearchController>.value(
          value: _controller.searchController,
        ),
      ],
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: PlanMapLayer(
                  onMapCreated: (GoogleMapController controller) {
                    _mapController = controller;
                  },
                  onMapTap: (LatLng location) {
                    if (_controller.isSelectingLocation) {
                      _handleSelectMapCoordinate(location);
                    } else if (_controller.searchController.activeField !=
                        ActiveSearchField.none) {
                      FocusScope.of(context).unfocus();
                      _controller.searchController.closeSearch();
                    }
                  },
                  onRecenterPressed: () {
                    final pos = _controller.currentPosition;
                    if (pos != null && _mapController != null) {
                      _mapController!.animateCamera(
                        CameraUpdate.newCameraPosition(
                          CameraPosition(
                            target: LatLng(pos.latitude, pos.longitude),
                            zoom: 15,
                          ),
                        ),
                      );
                    } else {
                      _controller.detectCurrentLocation();
                    }
                  },
                ),
              ),
              Selector<PlanController, ({bool selecting, bool forFrom})>(
                selector: (_, PlanController c) => (
                  selecting: c.isSelectingLocation,
                  forFrom: c.selectingForFromField,
                ),
                builder: (
                  BuildContext context,
                  ({bool selecting, bool forFrom}) pick,
                  Widget? _,
                ) {
                  if (!pick.selecting) return const SizedBox.shrink();
                  return Positioned.fill(
                    child: MapPickOverlay(
                      forFromField: pick.forFrom,
                      onConfirmCenter: _handleConfirmCameraCenterPick,
                      onCancel: _handleCancelMapPick,
                    ),
                  );
                },
              ),
              Selector<PlanController, ({String error, bool selecting})>(
                selector: (_, PlanController c) => (
                  error: c.errorMessage,
                  selecting: c.isSelectingLocation,
                ),
                builder: (
                  BuildContext context,
                  ({String error, bool selecting}) vm,
                  Widget? _,
                ) {
                  if (vm.error.isEmpty || vm.selecting) {
                    return const SizedBox.shrink();
                  }
                  return PositionedDirectional(
                    top: topInset + AppSpace.md,
                    start: AppSpace.lg,
                    end: AppSpace.lg,
                    child: PlanErrorBanner(
                      message: vm.error,
                      onDismiss: _controller.dismissError,
                    ),
                  );
                },
              ),
              NotificationListener<DraggableScrollableNotification>(
                onNotification: (DraggableScrollableNotification notification) {
                  _controller.onSheetExtentChanged(
                    notification.extent,
                    viewportHeight: screenHeight,
                  );
                  return false;
                },
                child: DraggableScrollableSheet(
                  controller: _sheetController,
                  initialChildSize: 0.52,
                  minChildSize: 0.15,
                  maxChildSize: 0.85,
                  snap: true,
                  snapSizes: PlanController.snapDetents,
                  builder: (
                    BuildContext context,
                    ScrollController scrollController,
                  ) {
                    return AppSheet(
                      child: Selector<PlanController, bool>(
                        selector: (_, PlanController c) =>
                            c.isSelectingLocation,
                        builder: (
                          BuildContext context,
                          bool isSelecting,
                          Widget? _,
                        ) {
                          return CustomScrollView(
                            controller: scrollController,
                            slivers: [
                              SliverPadding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  AppSpace.lg,
                                  AppSpace.sm,
                                  AppSpace.lg,
                                  AppSpace.xxl,
                                ),
                                sliver: SliverList.list(
                                  children: [
                                    if (!isSelecting) ...[
                                      Selector<
                                          PlanController,
                                          ({
                                            bool loadingLocation,
                                            bool loadingRoute,
                                          })>(
                                        selector: (_, PlanController c) => (
                                          loadingLocation: c.loadingLocation,
                                          loadingRoute: c.isLoadingRoute,
                                        ),
                                        builder: (
                                          BuildContext context,
                                          ({
                                            bool loadingLocation,
                                            bool loadingRoute,
                                          }) flags,
                                          Widget? _,
                                        ) {
                                          return RouteSearchCard(
                                            fromController:
                                                _controller.fromController,
                                            toController:
                                                _controller.toController,
                                            fromFocusNode: _fromFocusNode,
                                            toFocusNode: _toFocusNode,
                                            loadingLocation:
                                                flags.loadingLocation,
                                            loadingRoute: flags.loadingRoute,
                                            onFromTap: () => _controller
                                                .searchController
                                                .activateField(
                                              ActiveSearchField.from,
                                              currentText: _controller
                                                  .fromController.text,
                                            ),
                                            onToTap: () => _controller
                                                .searchController
                                                .activateField(
                                              ActiveSearchField.to,
                                              currentText:
                                                  _controller.toController.text,
                                            ),
                                            onFromChanged:
                                                _controller.onFromTextChanged,
                                            onToChanged:
                                                _controller.onToTextChanged,
                                            onClearFrom:
                                                _controller.clearFromField,
                                            onClearTo: _controller.clearToField,
                                            onSwap: _controller.swapFields,
                                            onMapPickTo: () =>
                                                _handleStartMapPick(
                                              forFromField: false,
                                            ),
                                            onSearch: _handlePlanRoute,
                                          );
                                        },
                                      ),
                                      const SizedBox(height: AppSpace.sm),
                                      QuickActionsRow(
                                        onUseMyLocation: () {
                                          FocusScope.of(context).unfocus();
                                          _controller.useMyLocation();
                                        },
                                        onMapPickTo: () => _handleStartMapPick(
                                          forFromField: false,
                                        ),
                                      ),
                                      LandmarkSuggestions(
                                        onSelectPrediction:
                                            _handleSelectPrediction,
                                        onPickFromMap: (bool forFrom) =>
                                            _handleStartMapPick(
                                          forFromField: forFrom,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpace.md),
                                      _PlanResultsSection(
                                        onSelectAlternative: (int index) async {
                                          final LatLngBounds? bounds =
                                              await _controller
                                                  .selectAlternative(index);
                                          if (!mounted ||
                                              _isDisposed ||
                                              bounds == null ||
                                              _mapController == null) {
                                            return;
                                          }
                                          try {
                                            await _mapController!.animateCamera(
                                              CameraUpdate.newLatLngBounds(
                                                bounds,
                                                60,
                                              ),
                                            );
                                          } catch (_) {}
                                        },
                                        onLandmarkTap: (LandmarkModel lm) {
                                          _mapController?.animateCamera(
                                            CameraUpdate.newLatLngZoom(
                                              lm.latLng,
                                              16,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanResultsSection extends StatelessWidget {
  final ValueChanged<LandmarkModel> onLandmarkTap;
  final ValueChanged<int> onSelectAlternative;

  const _PlanResultsSection({
    required this.onLandmarkTap,
    required this.onSelectAlternative,
  });

  @override
  Widget build(BuildContext context) {
    final PlanController controller = context.read<PlanController>();

    return Selector<
        PlanController,
        ({
          PlanRouteStatus status,
          RouteResult? result,
          List<RouteResult> alternatives,
          int selectedIndex,
        })>(
      selector: (_, PlanController c) => (
        status: c.routeStatus,
        result: c.routeResult,
        alternatives: c.routeAlternatives,
        selectedIndex: c.selectedAlternativeIndex,
      ),
      builder: (
        BuildContext context,
        ({
          PlanRouteStatus status,
          RouteResult? result,
          List<RouteResult> alternatives,
          int selectedIndex,
        }) vm,
        Widget? _,
      ) {
        if (vm.status == PlanRouteStatus.loading) {
          return const TimelineSkeleton();
        }

        final RouteResult? result = vm.result;
        if (result != null &&
            (result.status == 'success' || result.status == 'walking')) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (vm.alternatives.length >= 2 &&
                  result.status == 'success' &&
                  result.transferCount >= 1)
                RouteAlternativesBar(
                  alternatives: vm.alternatives,
                  selectedIndex: vm.selectedIndex,
                  onSelect: onSelectAlternative,
                ),
              TransitTimeline(
                result: result,
                startLocation: controller.startLocation,
                endLocation: controller.endLocation,
                fromLabel: controller.fromController.text,
                toLabel: controller.toController.text,
                stopsBuilder: controller.landmarksForSegment,
                directionBuilder: controller.directionModelForSegment,
                onLandmarkTap: onLandmarkTap,
              ),
            ],
          );
        }

        return Selector<LandmarkSearchController, bool>(
          selector: (_, LandmarkSearchController s) =>
              s.activeField == ActiveSearchField.none,
          builder: (BuildContext context, bool searchClosed, Widget? _) {
            if (!searchClosed) return const SizedBox.shrink();
            return ValueListenableBuilder<double>(
              valueListenable: controller.sheetExtentNotifier,
              builder: (BuildContext context, double extent, Widget? _) {
                if (extent <= 0.45) return const SizedBox.shrink();
                return const HowItWorksSection();
              },
            );
          },
        );
      },
    );
  }
}
