import 'package:cloud_firestore/cloud_firestore.dart';
import 'transport_enums.dart';

/// Represents a Super Administrator in the `admins` collection.
class AdminModel {
  final String uid;
  final String email;
  final AdminRole role;
  final RecordStatus status;
  final DateTime createdAt;

  const AdminModel({
    required this.uid,
    required this.email,
    this.role = AdminRole.SUPER_ADMIN,
    this.status = RecordStatus.ACTIVE,
    required this.createdAt,
  });

  factory AdminModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return AdminModel.fromMap(data, documentId: doc.id);
  }

  factory AdminModel.fromMap(Map<String, dynamic> data, {String? documentId}) {
    return AdminModel(
      uid: (data['uid'] as String?) ?? documentId ?? '',
      email: (data['email'] as String?) ?? '',
      role: AdminRole.fromFirestore(data['role'] as String?),
      status: RecordStatus.fromFirestore(data['status'] as String?),
      createdAt: FirestoreTimestampParser.parseDateTime(data['createdAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'email': email,
      'role': role.toFirestore(),
      'status': status.toFirestore(),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  AdminModel copyWith({
    String? uid,
    String? email,
    AdminRole? role,
    RecordStatus? status,
    DateTime? createdAt,
  }) {
    return AdminModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      role: role ?? this.role,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
