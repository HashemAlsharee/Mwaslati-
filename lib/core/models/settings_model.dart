import 'package:cloud_firestore/cloud_firestore.dart';
import 'transport_enums.dart';

/// Represents the global system configuration stored in `settings/general`.
class SettingsModel {
  final int transferThreshold;
  final int walkingThreshold;
  final String maintenanceMessage;
  final String currentVersionId;
  final List<String> enabledCities;
  final DateTime updatedAt;
  final String updatedBy;

  const SettingsModel({
    this.transferThreshold = 150,
    this.walkingThreshold = 500,
    this.maintenanceMessage = '',
    this.currentVersionId = 'v1',
    this.enabledCities = const ['sanaa'],
    required this.updatedAt,
    this.updatedBy = 'system',
  });

  factory SettingsModel.defaults() {
    return SettingsModel(
      transferThreshold: 150,
      walkingThreshold: 500,
      maintenanceMessage: '',
      currentVersionId: 'v1',
      enabledCities: const ['sanaa'],
      updatedAt: DateTime.now(),
      updatedBy: 'system',
    );
  }

  factory SettingsModel.fromFirestore(DocumentSnapshot doc) {
    final Map<String, dynamic> data =
        (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SettingsModel.fromMap(data);
  }

  factory SettingsModel.fromMap(Map<String, dynamic> data) {
    final List<String> cities = (data['enabledCities'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        <String>['sanaa'];

    return SettingsModel(
      transferThreshold: ((data['transferThreshold'] as num?) ?? 150).toInt(),
      walkingThreshold: ((data['walkingThreshold'] as num?) ?? 500).toInt(),
      maintenanceMessage: (data['maintenanceMessage'] as String?) ?? '',
      currentVersionId: (data['currentVersionId'] as String?) ?? 'v1',
      enabledCities: cities,
      updatedAt: FirestoreTimestampParser.parseDateTime(data['updatedAt']),
      updatedBy: (data['updatedBy'] as String?) ?? 'system',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'transferThreshold': transferThreshold,
      'walkingThreshold': walkingThreshold,
      'maintenanceMessage': maintenanceMessage,
      'currentVersionId': currentVersionId,
      'enabledCities': enabledCities,
      'updatedAt': Timestamp.fromDate(updatedAt),
      'updatedBy': updatedBy,
    };
  }

  SettingsModel copyWith({
    int? transferThreshold,
    int? walkingThreshold,
    String? maintenanceMessage,
    String? currentVersionId,
    List<String>? enabledCities,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return SettingsModel(
      transferThreshold: transferThreshold ?? this.transferThreshold,
      walkingThreshold: walkingThreshold ?? this.walkingThreshold,
      maintenanceMessage: maintenanceMessage ?? this.maintenanceMessage,
      currentVersionId: currentVersionId ?? this.currentVersionId,
      enabledCities: enabledCities ?? this.enabledCities,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }
}
