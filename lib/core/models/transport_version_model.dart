import 'package:cloud_firestore/cloud_firestore.dart';
import 'transport_enums.dart';

/// Represents a dataset version in the `transport_versions` collection.
/// Constraint: Exactly one document may have `published == true`.
class TransportVersionModel {
  final String versionId;
  final String description;
  final bool published;
  final DateTime? publishedAt;
  final DateTime createdAt;
  final String createdBy;

  const TransportVersionModel({
    required this.versionId,
    required this.description,
    this.published = false,
    this.publishedAt,
    required this.createdAt,
    required this.createdBy,
  });

  factory TransportVersionModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return TransportVersionModel.fromMap(data, documentId: doc.id);
  }

  factory TransportVersionModel.fromMap(Map<String, dynamic> data, {String? documentId}) {
    return TransportVersionModel(
      versionId: (data['versionId'] as String?) ?? documentId ?? '',
      description: (data['description'] as String?) ?? '',
      published: (data['published'] as bool?) ?? false,
      publishedAt: FirestoreTimestampParser.parseNullableDateTime(data['publishedAt']),
      createdAt: FirestoreTimestampParser.parseDateTime(data['createdAt']),
      createdBy: (data['createdBy'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'versionId': versionId,
      'description': description,
      'published': published,
      if (publishedAt != null) 'publishedAt': Timestamp.fromDate(publishedAt!),
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }

  TransportVersionModel copyWith({
    String? versionId,
    String? description,
    bool? published,
    DateTime? publishedAt,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return TransportVersionModel(
      versionId: versionId ?? this.versionId,
      description: description ?? this.description,
      published: published ?? this.published,
      publishedAt: publishedAt ?? this.publishedAt,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }
}
