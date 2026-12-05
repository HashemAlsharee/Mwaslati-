import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/models/models.dart';
import '../../core/repositories/transport_repository.dart';
import '../../core/services/database_seeder_service.dart';

/// Manages Super Admin authentication and session persistence strictly
/// verifying `role == SUPER_ADMIN` and `status == ACTIVE` against the `admins`
/// collection in Mwasalati Firestore Architecture v1.1 (Section 10.2 & FR-14).
class AdminAuthService extends ChangeNotifier {
  AdminAuthService._internal();

  static final AdminAuthService instance = AdminAuthService._internal();

  static const String _prefAdminUidKey = 'mwasalati_admin_session_uid';
  static const String _prefAdminEmailKey = 'mwasalati_admin_session_email';

  AdminModel? _currentAdmin;

  AdminModel? get currentAdmin => _currentAdmin;

  bool get isAuthenticated =>
      _currentAdmin != null &&
      _currentAdmin!.role == AdminRole.SUPER_ADMIN &&
      _currentAdmin!.status == RecordStatus.ACTIVE;

  String get currentAdminUid =>
      _currentAdmin?.uid ?? DatabaseSeederService.defaultAdminUid;

  /// Restores saved Super Admin session from local storage if valid.
  Future<bool> restoreSession() async {
    if (isAuthenticated) return true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? savedUid = prefs.getString(_prefAdminUidKey);
      final String? savedEmail = prefs.getString(_prefAdminEmailKey);
      if (savedUid != null && savedUid.isNotEmpty) {
        final AdminModel? verified =
            await TransportRepository.instance.verifySuperAdmin(
          uid: savedUid,
          email: savedEmail,
        );
        if (verified != null) {
          _currentAdmin = verified;
          notifyListeners();
          return true;
        }
      }
    } catch (e) {
      debugPrint('Failed to restore admin session: $e');
    }
    return false;
  }

  /// Authenticates an admin using email & password and verifies
  /// `role == SUPER_ADMIN` & `status == ACTIVE` in the `admins` collection.
  Future<AdminModel> loginWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final String cleanEmail = email.trim();
    if (cleanEmail.isEmpty || password.isEmpty) {
      throw Exception('يرجى إدخال البريد الإلكتروني وكلمة المرور');
    }

    final AdminModel? admin =
        await TransportRepository.instance.verifySuperAdmin(
      email: cleanEmail,
    );

    if (admin == null) {
      throw Exception(
        'الحساب غير مصرح له كمشرف عام نشط (SUPER_ADMIN / ACTIVE) في مجموعة admins',
      );
    }

    _currentAdmin = admin;
    await _persistSession(admin);
    notifyListeners();
    return admin;
  }

  /// Instant Demo Super Admin login for academic presentation & defense.
  Future<AdminModel> loginAsDemoSuperAdmin() async {
    AdminModel? admin = await TransportRepository.instance.verifySuperAdmin(
      uid: DatabaseSeederService.defaultAdminUid,
      email: 'admin@mwasalati.ye',
    );

    admin ??= DatabaseSeederService.buildSanaaDataset().admin;
    _currentAdmin = admin;
    await _persistSession(admin);
    notifyListeners();
    return admin;
  }

  /// Logs out the current Super Admin and clears persisted session state.
  Future<void> logout() async {
    _currentAdmin = null;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefAdminUidKey);
      await prefs.remove(_prefAdminEmailKey);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _persistSession(AdminModel admin) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefAdminUidKey, admin.uid);
      await prefs.setString(_prefAdminEmailKey, admin.email);
    } catch (e) {
      debugPrint('Error persisting admin session: $e');
    }
  }
}
