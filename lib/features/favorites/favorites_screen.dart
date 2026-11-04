import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/models/models.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/maps_service.dart';
import '../../core/services/local_favorites_service.dart';
import '../../core/widgets/trip_details_widget.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  int? expandedIndex;
  Map<int, String> selectedDirection = {};
  List<BusLine> allBusLines = [];
  List<BusLine> favoriteBusLines = [];
  Position? userLocation;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    LocalFavoritesService.instance.addListener(_onFavoritesUpdated);
    _loadFavoriteBusLines();
  }

  @override
  void dispose() {
    LocalFavoritesService.instance.removeListener(_onFavoritesUpdated);
    super.dispose();
  }

  void _onFavoritesUpdated() {
    if (!mounted) return;
    _syncFavoritesFromCache();
  }

  void _syncFavoritesFromCache() {
    final List<BusLine> matched = [];
    for (final BusLine busLine in allBusLines) {
      if (LocalFavoritesService.instance.isFavorite(
        busLine.lineId,
        lineCode: busLine.lineCode,
      )) {
        matched.add(busLine);
      }
    }
    setState(() {
      favoriteBusLines = matched;
      if (expandedIndex != null && expandedIndex! >= favoriteBusLines.length) {
        expandedIndex = null;
      }
    });
  }

  Future<void> _loadFavoriteBusLines() async {
    try {
      await LocalFavoritesService.instance.init();

      final Position? position = await MapsService.getCurrentLocation();
      if (position != null) {
        userLocation = position;
      }

      final List<BusLine> fetchedLines =
          await FirestoreService.getAllBusLines();

      if (!mounted) return;
      allBusLines = fetchedLines;
      _syncFavoritesFromCache();
      setState(() {
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _removeFavorite(BusLine busLine) async {
    await LocalFavoritesService.instance.removeFavorite(
      busLine.lineId,
      lineCode: busLine.lineCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'الخطوط المحفوظة',
            style: TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.black),
        ),
        body: favoriteBusLines.isEmpty
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.favorite_border,
                      size: 64,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'لا توجد خطوط في المفضلة',
                      style: TextStyle(color: Colors.grey, fontSize: 18),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'أضف خطوطك المفضلة من شاشة الخريطة للوصول السريع إليها',
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                itemCount: favoriteBusLines.length,
                itemBuilder: (context, index) {
                  final BusLine busLine = favoriteBusLines[index];
                  final bool isExpanded = expandedIndex == index;
                  final String direction = selectedDirection[index] ?? 'go';
                  final Color color = _getBusLineColor(busLine, index);
                  final RouteDirectionModel? activeDirModel =
                      busLine.directionModelFor(direction);

                  return Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      children: [
                        Material(
                          elevation: 2,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: color, width: 2),
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Semantics(
                                        label: 'إزالة من المفضلة',
                                        hint:
                                            'إزالة خط الباص من قائمة الخطوط المحفوظة',
                                        child: IconButton(
                                          icon: Icon(
                                            Icons.favorite,
                                            color: color,
                                            size: 30,
                                          ),
                                          onPressed: () =>
                                              _removeFavorite(busLine),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              busLine.nameAr,
                                              style: const TextStyle(
                                                color: Colors.black,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if (activeDirModel != null)
                                              Text(
                                                '${activeDirModel.fare.amount} ${activeDirModel.fare.currency == 'YER' ? 'ريال' : activeDirModel.fare.currency} • ${activeDirModel.estimatedMinutes} دقيقة',
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                  fontSize: 12,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          busLine.lineCode,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 20,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                direction == 'go' && isExpanded
                                                    ? color
                                                    : Colors.white,
                                            foregroundColor:
                                                direction == 'go' && isExpanded
                                                    ? Colors.white
                                                    : color,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              side: BorderSide(color: color),
                                            ),
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              if (expandedIndex == index &&
                                                  direction == 'go') {
                                                expandedIndex = null;
                                              } else {
                                                expandedIndex = index;
                                                selectedDirection[index] = 'go';
                                              }
                                            });
                                          },
                                          child: const Text(
                                            'ذهاب',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                direction == 'back' &&
                                                        isExpanded
                                                    ? color
                                                    : Colors.white,
                                            foregroundColor:
                                                direction == 'back' &&
                                                        isExpanded
                                                    ? Colors.white
                                                    : color,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              side: BorderSide(color: color),
                                            ),
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              if (expandedIndex == index &&
                                                  direction == 'back') {
                                                expandedIndex = null;
                                              } else {
                                                expandedIndex = index;
                                                selectedDirection[index] =
                                                    'back';
                                              }
                                            });
                                          },
                                          child: const Text(
                                            'عودة',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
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
                            landmarks:
                                FirestoreService.getLandmarksWithDistances(
                              busLine,
                              direction,
                              userLocation,
                            ),
                            routeDirection: activeDirModel,
                            color: color,
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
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
}
