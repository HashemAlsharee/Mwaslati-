import 'package:cloud_firestore/cloud_firestore.dart';
import 'transport_enums.dart';

/// Represents bus line metadata in the `bus_lines` collection.
/// Route geometry is intentionally stored in `route_directions`.
class BusLineModel {
  final String lineId;
  final String lineCode;
  final String cityId;
  final String nameAr;
  final String nameEn;
  final String routeColor;
  final String passengerCapacity;
  final RecordStatus status;
  final String versionId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? publishedAt;
  final String createdBy;
  final String updatedBy;

  const BusLineModel({
    required this.lineId,
    required this.lineCode,
    required this.cityId,
    required this.nameAr,
    required this.nameEn,
    this.routeColor = '#1976D2',
    this.passengerCapacity = '14',
    this.status = RecordStatus.ACTIVE,
    required this.versionId,
    required this.createdAt,
    required this.updatedAt,
    this.publishedAt,
    required this.createdBy,
    required this.updatedBy,
  });

  factory BusLineModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return BusLineModel.fromMap(data, documentId: doc.id);
  }

  factory BusLineModel.fromMap(Map<String, dynamic> data, {String? documentId}) {
    final DateTime now = DateTime.now();
    final String? rawCapacity = data['passengerCapacity']?.toString().trim();
    return BusLineModel(
      lineId: (data['lineId'] as String?) ?? documentId ?? '',
      lineCode: (data['lineCode'] as String?) ?? '',
      cityId: (data['cityId'] as String?) ?? 'sanaa',
      nameAr: (data['nameAr'] as String?) ?? '',
      nameEn: (data['nameEn'] as String?) ?? '',
      routeColor: (data['routeColor'] as String?) ?? '#1976D2',
      passengerCapacity:
          (rawCapacity != null && rawCapacity.isNotEmpty) ? rawCapacity : '14',
      status: RecordStatus.fromFirestore(data['status'] as String?),
      versionId: (data['versionId'] as String?) ?? 'v1',
      createdAt: FirestoreTimestampParser.parseDateTime(data['createdAt'], fallback: now),
      updatedAt: FirestoreTimestampParser.parseDateTime(data['updatedAt'], fallback: now),
      publishedAt: FirestoreTimestampParser.parseNullableDateTime(data['publishedAt']),
      createdBy: (data['createdBy'] as String?) ?? '',
      updatedBy: (data['updatedBy'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'lineId': lineId,
      'lineCode': lineCode,
      'cityId': cityId,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'routeColor': routeColor,
      'passengerCapacity': passengerCapacity,
      'status': status.toFirestore(),
      'versionId': versionId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      if (publishedAt != null) 'publishedAt': Timestamp.fromDate(publishedAt!),
      'createdBy': createdBy,
      'updatedBy': updatedBy,
    };
  }

  BusLineModel copyWith({
    String? lineId,
    String? lineCode,
    String? cityId,
    String? nameAr,
    String? nameEn,
    String? routeColor,
    String? passengerCapacity,
    RecordStatus? status,
    String? versionId,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? publishedAt,
    String? createdBy,
    String? updatedBy,
  }) {
    return BusLineModel(
      lineId: lineId ?? this.lineId,
      lineCode: lineCode ?? this.lineCode,
      cityId: cityId ?? this.cityId,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      routeColor: routeColor ?? this.routeColor,
      passengerCapacity: passengerCapacity ?? this.passengerCapacity,
      status: status ?? this.status,
      versionId: versionId ?? this.versionId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      publishedAt: publishedAt ?? this.publishedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
