import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'transport_enums.dart';

/// Represents an independent searchable landmark in the `landmarks` collection.
class LandmarkModel {
  final String landmarkId;
  final String cityId;
  final String nameAr;
  final String nameEn;
  final LandmarkCategory category;
  final GeoPoint location;
  final RecordStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String updatedBy;

  const LandmarkModel({
    required this.landmarkId,
    required this.cityId,
    required this.nameAr,
    required this.nameEn,
    this.category = LandmarkCategory.STATION,
    required this.location,
    this.status = RecordStatus.ACTIVE,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.updatedBy,
  });

  /// Convenience getter returning [location] as a Google Maps [LatLng].
  LatLng get latLng => LatLng(location.latitude, location.longitude);

  factory LandmarkModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return LandmarkModel.fromMap(data, documentId: doc.id);
  }

  factory LandmarkModel.fromMap(Map<String, dynamic> data, {String? documentId}) {
    final DateTime now = DateTime.now();
    GeoPoint geoPoint = const GeoPoint(15.3694, 44.1910);
    final rawLocation = data['location'];
    if (rawLocation is GeoPoint) {
      geoPoint = rawLocation;
    } else if (rawLocation is Map<String, dynamic>) {
      geoPoint = GeoPoint(
        ((rawLocation['latitude'] as num?) ?? 15.3694).toDouble(),
        ((rawLocation['longitude'] as num?) ?? 44.1910).toDouble(),
      );
    }

    return LandmarkModel(
      landmarkId: (data['landmarkId'] as String?) ?? documentId ?? '',
      cityId: (data['cityId'] as String?) ?? 'sanaa',
      nameAr: (data['nameAr'] as String?) ?? '',
      nameEn: (data['nameEn'] as String?) ?? '',
      category: LandmarkCategory.fromFirestore(data['category'] as String?),
      location: geoPoint,
      status: RecordStatus.fromFirestore(data['status'] as String?),
      createdAt: FirestoreTimestampParser.parseDateTime(data['createdAt'], fallback: now),
      updatedAt: FirestoreTimestampParser.parseDateTime(data['updatedAt'], fallback: now),
      createdBy: (data['createdBy'] as String?) ?? '',
      updatedBy: (data['updatedBy'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'landmarkId': landmarkId,
      'cityId': cityId,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'category': category.toFirestore(),
      'location': location,
      'status': status.toFirestore(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdBy': createdBy,
      'updatedBy': updatedBy,
    };
  }

  LandmarkModel copyWith({
    String? landmarkId,
    String? cityId,
    String? nameAr,
    String? nameEn,
    LandmarkCategory? category,
    GeoPoint? location,
    RecordStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
  }) {
    return LandmarkModel(
      landmarkId: landmarkId ?? this.landmarkId,
      cityId: cityId ?? this.cityId,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      category: category ?? this.category,
      location: location ?? this.location,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
