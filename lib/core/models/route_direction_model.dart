import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../utils/polyline_codec.dart';
import 'transport_enums.dart';

/// Represents the fare object embedded inside `route_directions`.
class FareModel {
  final num amount;
  final String currency;

  const FareModel({
    required this.amount,
    this.currency = 'YER',
  });

  factory FareModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) {
      return const FareModel(amount: 0, currency: 'YER');
    }
    return FareModel(
      amount: (map['amount'] as num?) ?? 0,
      currency: (map['currency'] as String?) ?? 'YER',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'amount': amount,
      'currency': currency,
    };
  }

  FareModel copyWith({
    num? amount,
    String? currency,
  }) {
    return FareModel(
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
    );
  }
}

/// Represents a directional transportation path (`GO` or `BACK`) in the `route_directions` collection.
class RouteDirectionModel {
  final String directionId;
  final String lineId;
  final String cityId;
  final DirectionType direction;
  final String displayNameAr;
  final String displayNameEn;
  final String startLandmarkId;
  final String endLandmarkId;
  final String encodedPolyline;
  final List<String> landmarkIds;
  final FareModel fare;
  final double distanceKm;
  final int estimatedMinutes;
  final String passengerCapacity;
  final RecordStatus status;
  final String versionId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String updatedBy;

  const RouteDirectionModel({
    required this.directionId,
    required this.lineId,
    required this.cityId,
    required this.direction,
    required this.displayNameAr,
    required this.displayNameEn,
    required this.startLandmarkId,
    required this.endLandmarkId,
    required this.encodedPolyline,
    required this.landmarkIds,
    required this.fare,
    required this.distanceKm,
    this.estimatedMinutes = 0,
    this.passengerCapacity = '14',
    this.status = RecordStatus.ACTIVE,
    required this.versionId,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.updatedBy,
  });

  /// Decodes [encodedPolyline] into a list of [LatLng] points on demand.
  List<LatLng> get decodedPolyline => PolylineCodec.decodePolyline(encodedPolyline);

  factory RouteDirectionModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return RouteDirectionModel.fromMap(data, documentId: doc.id);
  }

  factory RouteDirectionModel.fromMap(Map<String, dynamic> data, {String? documentId}) {
    final DateTime now = DateTime.now();
    final List<String> landmarks = (data['landmarkIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        <String>[];
    final String? rawCapacity = data['passengerCapacity']?.toString().trim();

    return RouteDirectionModel(
      directionId: (data['directionId'] as String?) ?? documentId ?? '',
      lineId: (data['lineId'] as String?) ?? '',
      cityId: (data['cityId'] as String?) ?? 'sanaa',
      direction: DirectionType.fromFirestore(data['direction'] as String?),
      displayNameAr: (data['displayNameAr'] as String?) ?? '',
      displayNameEn: (data['displayNameEn'] as String?) ?? '',
      startLandmarkId: (data['startLandmarkId'] as String?) ?? '',
      endLandmarkId: (data['endLandmarkId'] as String?) ?? '',
      encodedPolyline: (data['encodedPolyline'] as String?) ?? '',
      landmarkIds: landmarks,
      fare: FareModel.fromMap(data['fare'] as Map<String, dynamic>?),
      distanceKm: ((data['distanceKm'] as num?) ?? 0.0).toDouble(),
      estimatedMinutes: ((data['estimatedMinutes'] as num?) ?? 0).toInt(),
      passengerCapacity:
          (rawCapacity != null && rawCapacity.isNotEmpty) ? rawCapacity : '14',
      status: RecordStatus.fromFirestore(data['status'] as String?),
      versionId: (data['versionId'] as String?) ?? 'v1',
      createdAt: FirestoreTimestampParser.parseDateTime(data['createdAt'], fallback: now),
      updatedAt: FirestoreTimestampParser.parseDateTime(data['updatedAt'], fallback: now),
      createdBy: (data['createdBy'] as String?) ?? '',
      updatedBy: (data['updatedBy'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'directionId': directionId,
      'lineId': lineId,
      'cityId': cityId,
      'direction': direction.toFirestore(),
      'displayNameAr': displayNameAr,
      'displayNameEn': displayNameEn,
      'startLandmarkId': startLandmarkId,
      'endLandmarkId': endLandmarkId,
      'encodedPolyline': encodedPolyline,
      'landmarkIds': landmarkIds,
      'fare': fare.toMap(),
      'distanceKm': distanceKm,
      'estimatedMinutes': estimatedMinutes,
      'passengerCapacity': passengerCapacity,
      'status': status.toFirestore(),
      'versionId': versionId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdBy': createdBy,
      'updatedBy': updatedBy,
    };
  }

  RouteDirectionModel copyWith({
    String? directionId,
    String? lineId,
    String? cityId,
    DirectionType? direction,
    String? displayNameAr,
    String? displayNameEn,
    String? startLandmarkId,
    String? endLandmarkId,
    String? encodedPolyline,
    List<String>? landmarkIds,
    FareModel? fare,
    double? distanceKm,
    int? estimatedMinutes,
    String? passengerCapacity,
    RecordStatus? status,
    String? versionId,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
  }) {
    return RouteDirectionModel(
      directionId: directionId ?? this.directionId,
      lineId: lineId ?? this.lineId,
      cityId: cityId ?? this.cityId,
      direction: direction ?? this.direction,
      displayNameAr: displayNameAr ?? this.displayNameAr,
      displayNameEn: displayNameEn ?? this.displayNameEn,
      startLandmarkId: startLandmarkId ?? this.startLandmarkId,
      endLandmarkId: endLandmarkId ?? this.endLandmarkId,
      encodedPolyline: encodedPolyline ?? this.encodedPolyline,
      landmarkIds: landmarkIds ?? this.landmarkIds,
      fare: fare ?? this.fare,
      distanceKm: distanceKm ?? this.distanceKm,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      passengerCapacity: passengerCapacity ?? this.passengerCapacity,
      status: status ?? this.status,
      versionId: versionId ?? this.versionId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
