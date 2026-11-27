import '../models/missing_person.dart';
import '../services/auth_service.dart';

/// Privacy helpers: contact masking and admin-only analytics.
class PrivacyUtils {
  static bool get isAdmin => AuthService().isCurrentAdmin;

  static bool isOwner(MissingPerson person) {
    final uid = AuthService().userId;
    return uid.isNotEmpty && person.reportedBy != null && person.reportedBy == uid;
  }

  static bool canViewContact(MissingPerson person) {
    return isAdmin || isOwner(person);
  }

  static String maskPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.length < 4) return '••••••••';
    return '••••••${digits.substring(digits.length - 4)}';
  }

  static String displayPhone(String phone, {required bool canView}) {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return 'Not provided';
    return canView ? trimmed : maskPhone(trimmed);
  }

  static String shareContactLine(MissingPerson person) {
    if (canViewContact(person)) {
      return 'If seen or found, please call: ${person.contactNumber}';
    }
    return 'If seen or found, please use the app Contact button or call National Emergency 112';
  }
}
