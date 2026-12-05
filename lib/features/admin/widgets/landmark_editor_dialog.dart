import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/trip_details_widget.dart';

/// Interactive Dialog for creating or editing a [LandmarkModel]
/// (Section 10.7 & FR-15 of Mwasalati Firestore Architecture v1.1).
///
/// Includes a mini interactive Google Map allowing the Super Admin to tap
/// directly on Sana'a streets to pick exact `GeoPoint` coordinates.
class LandmarkEditorDialog extends StatefulWidget {
  final LandmarkModel? existing;
  final List<CityModel> cities;
  final String adminUid;
  final int nextLandmarkNumber;

  const LandmarkEditorDialog({
    super.key,
    this.existing,
    required this.cities,
    required this.adminUid,
    this.nextLandmarkNumber = 15,
  });

  @override
  State<LandmarkEditorDialog> createState() => _LandmarkEditorDialogState();
}

class _LandmarkEditorDialogState extends State<LandmarkEditorDialog> {
  late TextEditingController _idCtrl;
  late TextEditingController _nameArCtrl;
  late TextEditingController _nameEnCtrl;
  late TextEditingController _latCtrl;
  late TextEditingController _lngCtrl;

  late String _selectedCityId;
  late LandmarkCategory _selectedCategory;
  late RecordStatus _selectedStatus;
  late LatLng _selectedPosition;

  @override
  void initState() {
    super.initState();
    final LandmarkModel? ex = widget.existing;
    final String defaultId = ex?.landmarkId ??
        'land_${widget.nextLandmarkNumber.toString().padLeft(3, '0')}';

    _selectedCityId = ex?.cityId ??
        (widget.cities.isNotEmpty ? widget.cities.first.cityId : 'sanaa');
    _selectedCategory = ex?.category ?? LandmarkCategory.STATION;
    _selectedStatus = ex?.status ?? RecordStatus.ACTIVE;
    _selectedPosition = ex?.latLng ??
        const LatLng(
          AppConstants.defaultLatitude,
          AppConstants.defaultLongitude,
        );

    _idCtrl = TextEditingController(text: defaultId);
    _nameArCtrl = TextEditingController(text: ex?.nameAr ?? '');
    _nameEnCtrl = TextEditingController(text: ex?.nameEn ?? '');
    _latCtrl = TextEditingController(
      text: _selectedPosition.latitude.toStringAsFixed(6),
    );
    _lngCtrl = TextEditingController(
      text: _selectedPosition.longitude.toStringAsFixed(6),
    );
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameArCtrl.dispose();
    _nameEnCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  void _onMapTap(LatLng pos) {
    setState(() {
      _selectedPosition = pos;
      _latCtrl.text = pos.latitude.toStringAsFixed(6);
      _lngCtrl.text = pos.longitude.toStringAsFixed(6);
    });
  }

  void _submit() {
    final String id = _idCtrl.text.trim();
    final String nameAr = _nameArCtrl.text.trim();
    final String nameEn = _nameEnCtrl.text.trim();

    if (id.isEmpty || nameAr.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال معرف المعلم والاسم بالعربية'),
        ),
      );
      return;
    }

    final double lat =
        double.tryParse(_latCtrl.text.trim()) ?? _selectedPosition.latitude;
    final double lng =
        double.tryParse(_lngCtrl.text.trim()) ?? _selectedPosition.longitude;
    final DateTime now = DateTime.now();

    final LandmarkModel model = LandmarkModel(
      landmarkId: id,
      cityId: _selectedCityId,
      nameAr: nameAr,
      nameEn: nameEn.isEmpty ? nameAr : nameEn,
      category: _selectedCategory,
      location: GeoPoint(lat, lng),
      status: _selectedStatus,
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
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        insetPadding: const EdgeInsets.all(AppSpace.lg),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 700),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.lg,
                  vertical: AppSpace.md,
                ),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.card),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.place, color: scheme.secondary),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? 'إضافة معلم أو موقف جديد (Landmark)'
                            : 'تعديل المعلم (${widget.existing!.nameAr})',
                        style: textTheme.titleMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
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
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _idCtrl,
                              readOnly: widget.existing != null,
                              decoration: const InputDecoration(
                                labelText: 'معرف المعلم (landmarkId)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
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
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _nameArCtrl,
                              decoration: const InputDecoration(
                                labelText: 'الاسم بالعربية (nameAr)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _nameEnCtrl,
                              decoration: const InputDecoration(
                                labelText: 'الاسم بالإنجليزية (nameEn)',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<LandmarkCategory>(
                              value: _selectedCategory,
                              decoration: const InputDecoration(
                                labelText: 'الفئة (category)',
                                isDense: true,
                              ),
                              items: LandmarkCategory.values.map((cat) {
                                return DropdownMenuItem<LandmarkCategory>(
                                  value: cat,
                                  child: Row(
                                    children: [
                                      Icon(
                                        LandmarkCategoryUiHelper.iconFor(cat),
                                        size: 16,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${LandmarkCategoryUiHelper.labelAr(cat)} (${cat.toFirestore()})',
                                        style: const TextStyle(fontSize: 13),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedCategory = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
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
                      const SizedBox(height: 14),
                      Text(
                        'انقر على الخريطة المصغرة لتحديد موقع المعلم بدقة (GeoPoint location):',
                        style: textTheme.labelLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        child: SizedBox(
                          height: 220,
                          width: double.infinity,
                          child: GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: _selectedPosition,
                              zoom: 14.5,
                            ),
                            markers: {
                              Marker(
                                markerId: const MarkerId('picked_landmark'),
                                position: _selectedPosition,
                                infoWindow: InfoWindow(
                                  title: _nameArCtrl.text.isEmpty
                                      ? 'موقع المعلم'
                                      : _nameArCtrl.text,
                                ),
                              ),
                            },
                            onTap: _onMapTap,
                            myLocationButtonEnabled: false,
                            zoomControlsEnabled: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _latCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'خط العرض (Latitude)',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _lngCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'خط الطول (Longitude)',
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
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
                        backgroundColor: scheme.secondary,
                        foregroundColor: scheme.onSecondary,
                      ),
                      onPressed: _submit,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('حفظ المعلم'),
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
