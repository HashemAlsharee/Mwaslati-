import 'package:cloud_firestore/cloud_firestore.dart';
import 'transport_enums.dart';

/// Represents a supported Yemeni city in the `cities` collection.
class CityModel {
  final String cityId;
  final String nameAr;
  final String nameEn;
  final String country;
  final RecordStatus status;
  final String versionId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final String updatedBy;

  const CityModel({
    required this.cityId,
    required this.nameAr,
    required this.nameEn,
    this.country = 'YE',
    this.status = RecordStatus.ACTIVE,
    required this.versionId,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    required this.updatedBy,
  });

  factory CityModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return CityModel.fromMap(data, documentId: doc.id);
  }

  factory CityModel.fromMap(Map<String, dynamic> data, {String? documentId}) {
    final DateTime now = DateTime.now();
    return CityModel(
      cityId: (data['cityId'] as String?) ?? documentId ?? '',
      nameAr: (data['nameAr'] as String?) ?? '',
      nameEn: (data['nameEn'] as String?) ?? '',
      country: (data['country'] as String?) ?? 'YE',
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
      'cityId': cityId,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'country': country,
      'status': status.toFirestore(),
      'versionId': versionId,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdBy': createdBy,
      'updatedBy': updatedBy,
    };
  }

  CityModel copyWith({
    String? cityId,
    String? nameAr,
    String? nameEn,
    String? country,
    RecordStatus? status,
    String? versionId,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? updatedBy,
  }) {
    return CityModel(
      cityId: cityId ?? this.cityId,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      country: country ?? this.country,
      status: status ?? this.status,
      versionId: versionId ?? this.versionId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
