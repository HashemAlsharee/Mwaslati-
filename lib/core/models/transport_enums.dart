// ignore_for_file: constant_identifier_names

import 'package:cloud_firestore/cloud_firestore.dart';

/// Record status enumeration across Mwasalati Firestore Architecture v1.1.
/// Soft delete only (`ACTIVE` | `ARCHIVED`).
enum RecordStatus {
  ACTIVE,
  ARCHIVED;

  String toFirestore() => name;

  static RecordStatus fromFirestore(String? value) {
    switch (value?.toUpperCase()) {
      case 'ARCHIVED':
        return RecordStatus.ARCHIVED;
      case 'ACTIVE':
      default:
        return RecordStatus.ACTIVE;
    }
  }
}

/// Route direction enumeration (`GO` | `BACK`).
enum DirectionType {
  GO,
  BACK;

  String toFirestore() => name;

  static DirectionType fromFirestore(String? value) {
    switch (value?.toUpperCase()) {
      case 'BACK':
        return DirectionType.BACK;
      case 'GO':
      default:
        return DirectionType.GO;
    }
  }
}

/// Landmark category enumeration.
enum LandmarkCategory {
  EDUCATION,
  HOSPITAL,
  GOVERNMENT,
  MARKET,
  MALL,
  PARK,
  STATION,
  OTHER;

  String toFirestore() => name;

  static LandmarkCategory fromFirestore(String? value) {
    switch (value?.toUpperCase()) {
      case 'EDUCATION':
        return LandmarkCategory.EDUCATION;
      case 'HOSPITAL':
        return LandmarkCategory.HOSPITAL;
      case 'GOVERNMENT':
        return LandmarkCategory.GOVERNMENT;
      case 'MARKET':
        return LandmarkCategory.MARKET;
      case 'MALL':
        return LandmarkCategory.MALL;
      case 'PARK':
        return LandmarkCategory.PARK;
      case 'STATION':
        return LandmarkCategory.STATION;
      case 'OTHER':
      default:
        return LandmarkCategory.OTHER;
    }
  }
}

/// Administrative role enumeration (`SUPER_ADMIN`).
enum AdminRole {
  SUPER_ADMIN;

  String toFirestore() => name;

  static AdminRole fromFirestore(String? value) {
    return AdminRole.SUPER_ADMIN;
  }
}

/// Helper utilities for safe Firestore Timestamp parsing.
class FirestoreTimestampParser {
  const FirestoreTimestampParser._();

  static DateTime parseDateTime(dynamic value, {DateTime? fallback}) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is String) {
      return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    return fallback ?? DateTime.now();
  }

  static DateTime? parseNullableDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}

/// Formatting and filtering helpers for bus passenger capacity (`7`, `14`, `24`, `7/14`).
abstract final class PassengerCapacityFormatter {
  static String format(String capacity) {
    final String trimmed = capacity.trim();
    if (trimmed.isEmpty) return 'غير محدد';
    final int? numeric = int.tryParse(trimmed);
    if (numeric != null && numeric >= 3 && numeric <= 10) {
      return '$trimmed ركاب';
    }
    return '$trimmed راكب';
  }

  static bool matchesFilter(String lineCapacity, String? filterValue) {
    if (filterValue == null || filterValue.isEmpty) return true;
    final List<String> parts = lineCapacity
        .split('/')
        .map((String e) => e.trim())
        .where((String e) => e.isNotEmpty)
        .toList();
    return parts.contains(filterValue.trim());
  }
}
